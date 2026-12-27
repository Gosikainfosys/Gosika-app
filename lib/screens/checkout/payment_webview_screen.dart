import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants.dart';
import '../../core/payment_utils.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/review_provider.dart';
import '../../services/checkout_service.dart';
import '../../services/order_service.dart';

class PaymentWebViewScreen extends ConsumerStatefulWidget {
  final String orderId;
  final String method;
  final String? paymentUrl;
  final Map<String, dynamic>? paymentForm;

  const PaymentWebViewScreen({
    super.key,
    required this.orderId,
    required this.method,
    this.paymentUrl,
    this.paymentForm,
  });

  @override
  ConsumerState<PaymentWebViewScreen> createState() => _PaymentWebViewScreenState();
}

class _PaymentWebViewScreenState extends ConsumerState<PaymentWebViewScreen> with WidgetsBindingObserver {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _isVerifying = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
          onNavigationRequest: (request) {
            final url = request.url;

            // Only intercept return callbacks navigating back to Gosika backend or app scheme
            if (_isGosikaBackendCallback(url)) {
              if (_isFailureOrCancelCallback(url)) {
                _verifyPaymentAndFinish(isExplicitUserAction: true, isFailureCallback: true);
              } else {
                _verifyPaymentAndFinish(isExplicitUserAction: true);
              }
              return NavigationDecision.prevent;
            }

            // Allow all internal gateway navigation (e.g. *.esewa.com.np, *.khalti.com)
            return NavigationDecision.navigate;
          },
        ),
      );

    _loadPaymentContent();
  }

  bool _isGosikaBackendCallback(String urlString) {
    final uri = Uri.tryParse(urlString);
    if (uri == null) return false;

    // 1. App deep link schemes
    if (uri.scheme == 'gosika') return true;

    // 2. Gosika Backend Host verification
    final backendHost = Uri.tryParse(kBaseUrl)?.host ?? Uri.parse(kSiteOrigin).host;
    if (uri.host.toLowerCase() != backendHost.toLowerCase()) {
      return false;
    }

    // 3. Path checking on backend domain
    final path = uri.path.toLowerCase();
    return path.contains('/payments/callback') ||
        path.contains('/payments/esewa') ||
        path.contains('/payments/khalti');
  }

  bool _isFailureOrCancelCallback(String urlString) {
    if (!_isGosikaBackendCallback(urlString)) return false;
    final lower = urlString.toLowerCase();
    return lower.contains('failure') || lower.contains('cancel') || lower.contains('failed');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_isVerifying) {
      _verifyPaymentAndFinish(showLoading: false, isExplicitUserAction: false);
    }
  }

  String _buildEsewaPostFormHtml(String action, Map<String, dynamic> fields) {
    final buffer = StringBuffer();
    buffer.write('<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width, initial-scale=1.0"></head><body onload="document.forms[0].submit()">');
    buffer.write('<form method="POST" action="${_htmlEscape(action)}">');
    fields.forEach((key, value) {
      buffer.write('<input type="hidden" name="${_htmlEscape(key)}" value="${_htmlEscape(value?.toString() ?? '')}"/>');
    });
    buffer.write('</form>');
    buffer.write('<div style="display:flex;justify-content:center;align-items:center;height:100vh;font-family:sans-serif;color:#555;">Redirecting to payment gateway...</div>');
    buffer.write('</body></html>');
    return buffer.toString();
  }

  String _htmlEscape(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;');
  }

  Future<void> _loadPaymentContent() async {
    try {
      if (widget.paymentForm != null && widget.method.toLowerCase() == 'esewa') {
        final form = widget.paymentForm!;
        final action = form['action']?.toString() ?? '';
        final fields = form['fields'] as Map<String, dynamic>? ?? {};

        if (action.isNotEmpty && fields.isNotEmpty) {
          final html = _buildEsewaPostFormHtml(action, fields);
          await _controller.loadHtmlString(html, baseUrl: action);
          return;
        }
      }

      if (widget.paymentUrl != null && widget.paymentUrl!.isNotEmpty) {
        await _controller.loadRequest(Uri.parse(widget.paymentUrl!));
        return;
      }

      final apiClient = ref.read(apiClientProvider);
      final service = CheckoutService(apiClient);
      final paymentData = await service.initiatePayment(
        orderId: widget.orderId,
        method: widget.method,
      );

      if (widget.method.toLowerCase() == 'esewa' && paymentData['payment_form'] is Map) {
        final form = paymentData['payment_form'] as Map<String, dynamic>;
        final action = form['action']?.toString() ?? '';
        final fields = form['fields'] as Map<String, dynamic>? ?? {};

        if (action.isNotEmpty && fields.isNotEmpty) {
          final html = _buildEsewaPostFormHtml(action, fields);
          await _controller.loadHtmlString(html, baseUrl: action);
          return;
        }
      }

      final url = paymentData['payment_url']?.toString();
      if (url != null && url.isNotEmpty) {
        await _controller.loadRequest(Uri.parse(url));
      } else {
        throw Exception('No valid payment form or URL provided by payment gateway.');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Payment initiation error: $e'), backgroundColor: Colors.red),
        );
        context.pop();
      }
    }
  }

  Future<void> _verifyPaymentAndFinish({
    bool showLoading = true,
    bool isExplicitUserAction = false,
    bool isFailureCallback = false,
  }) async {
    if (_isVerifying) return;
    if (mounted) {
      setState(() {
        _isVerifying = true;
        if (showLoading) _isLoading = true;
        _statusMessage = 'Verifying payment status...';
      });
    }

    try {
      final apiClient = ref.read(apiClientProvider);
      final checkoutService = CheckoutService(apiClient);
      final orderService = OrderService(apiClient);

      if (widget.method.toLowerCase() == 'esewa') {
        try {
          await checkoutService.verifyEsewaByOrder(widget.orderId);
        } catch (_) {}
      }

      final order = await orderService.getOrderDetail(widget.orderId);
      final status = order.paymentStatus.toLowerCase();

      if (mounted) {
        if (status == 'paid') {
          ref.invalidate(productDetailProvider);
          ref.invalidate(allProductsProvider);
          ref.invalidate(featuredProductsProvider);
          ref.invalidate(productListProvider);
          ref.invalidate(orderListProvider);
          ref.invalidate(pendingReviewsProvider);
          ref.invalidate(customerReviewsProvider);
          context.go('/checkout/success', extra: order);
        } else if (status == 'pending') {
          // If payment is still in progress, do NOT block the screen with a modal dialog!
          if (isExplicitUserAction && !isFailureCallback) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Payment is still pending. Please complete the transaction on screen.'),
                duration: Duration(seconds: 3),
              ),
            );
          }
        } else {
          // Failed or cancelled status
          if (isExplicitUserAction || isFailureCallback) {
            _showStatusDialog(
              title: 'Payment ${order.paymentStatus.toUpperCase()}',
              message: 'Payment was not completed (Status: ${order.paymentStatus}). Your order #${order.orderNumber} has been preserved. You can retry payment anytime.',
              isSuccess: false,
              orderId: order.id,
            );
          }
        }
      }
    } catch (e) {
      if (mounted && isExplicitUserAction) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Verification error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isVerifying = false;
          _isLoading = false;
          _statusMessage = null;
        });
      }
    }
  }

  void _showStatusDialog({
    required String title,
    required String message,
    required bool isSuccess,
    required String orderId,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: TextStyle(color: isSuccess ? Colors.green : Colors.orange.shade800, fontWeight: FontWeight.bold)),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/orders/$orderId');
            },
            child: const Text('View Order Details'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryOrange, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/');
            },
            child: const Text('Go to Home'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final methodLabel = getPaymentMethodLabel(widget.method);

    return Scaffold(
      appBar: AppBar(
        title: Text('$methodLabel Payment'),
        actions: [
          IconButton(
            icon: const Icon(Icons.check_circle_outline),
            tooltip: 'Verify Payment Status',
            onPressed: _isVerifying ? null : () => _verifyPaymentAndFinish(isExplicitUserAction: true),
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading || _isVerifying)
            Container(
              color: Colors.white.withValues(alpha: 0.85),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(color: AppColors.primaryOrange),
                    const SizedBox(height: 16),
                    Text(
                      _statusMessage ?? 'Loading $methodLabel payment...',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: kNavy),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
