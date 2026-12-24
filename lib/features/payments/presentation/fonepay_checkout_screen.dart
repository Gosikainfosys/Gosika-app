import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/api_client.dart';
import '../data/payment_model.dart';
import '../data/payment_repository.dart';
import '../widgets/payment_status_widget.dart';
import 'payment_result_screen.dart';

/// Official Checkout by Fonepay handoff with deep-link / app-link recovery.
/// Status is always refreshed from Laravel, never from the deep-link URL.
class FonepayCheckoutScreen extends StatefulWidget {
  final FonepayPayment payment;
  final PaymentRepository repository;

  const FonepayCheckoutScreen({
    super.key,
    required this.payment,
    required this.repository,
  });

  @override
  State<FonepayCheckoutScreen> createState() => _FonepayCheckoutScreenState();
}

class _FonepayCheckoutScreenState extends State<FonepayCheckoutScreen> with WidgetsBindingObserver {
  late FonepayPayment _payment;
  StreamSubscription<Uri>? _linkSub;
  Timer? _pollTimer;
  bool _opened = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _payment = widget.payment;
    WidgetsBinding.instance.addObserver(this);
    _listenForReturnLinks();
    _startPolling();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _listenForReturnLinks() {
    final appLinks = AppLinks();
    _linkSub = appLinks.uriLinkStream.listen((uri) {
      if (uri.toString().contains('fonepay')) _refresh();
    });
  }

  void _startPolling() {
    _pollTimer?.cancel();
    if (_payment.isTerminal) return;
    _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) => _refresh());
  }

  Future<void> _refresh() async {
    try {
      final fresh = await widget.repository.refreshStatus(_payment.id);
      if (!mounted) return;
      setState(() { _payment = fresh; _error = null; });
      if (fresh.isPaid) {
        _pollTimer?.cancel();
        if (mounted) {
          Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => PaymentResultScreen(payment: fresh),
          ));
        }
      } else if (fresh.isTerminal) {
        _pollTimer?.cancel();
      }
    } catch (_) {
      // Closing the app or losing connectivity is not proof of failure.
      if (mounted) setState(() => _error = 'Unable to refresh status. Your payment may still be processing.');
    }
  }

  Future<void> _openCheckout() async {
    final url = _payment.checkoutUrl;
    if (url == null || url.isEmpty) return;
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        setState(() => _opened = true);
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.parseError(e));
    }
  }

  Future<void> _retry() async {
    try {
      final fresh = await widget.repository.retry(_payment.id);
      if (mounted) {
        setState(() { _payment = fresh; _opened = false; _error = null; });
        _startPolling();
      }
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.parseError(e));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _linkSub?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout by Fonepay')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(child: PaymentStatusWidget(status: _payment.status)),
          const SizedBox(height: 16),
          Text('Choose your bank or wallet in Fonepay to authorize NPR ${_payment.amount}'),
          const SizedBox(height: 16),
          if (_payment.checkoutUrl != null)
            ElevatedButton(
              onPressed: _openCheckout,
              child: Text(_opened ? 'Reopen Fonepay Checkout' : 'Continue to Fonepay Checkout'),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh payment status'),
          ),
          Text('Reference: ${_payment.prn ?? '-'}'),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: const TextStyle(color: Colors.orange)),
            ),
          if (['expired', 'failed', 'cancelled'].contains(_payment.status)) ...[
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _retry, child: const Text('Create a new payment attempt')),
          ],
        ],
      ),
    );
  }
}
