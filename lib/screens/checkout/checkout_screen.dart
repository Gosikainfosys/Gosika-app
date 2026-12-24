import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart' as legacy_provider;
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/api_client.dart';
import '../../core/payment_utils.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/cart_provider.dart';
import '../../providers/address_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/review_provider.dart';
import '../../models/address.dart';
import '../../models/cart_item.dart';
import '../../models/order.dart';
import '../../models/platform_config.dart';
import '../../services/checkout_service.dart';
import '../../services/platform_service.dart';
import '../../features/payments/data/payment_api.dart';
import '../../features/payments/data/payment_repository.dart';
import '../../features/payments/presentation/payment_method_screen.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  final List<String>? selectedItemIds;

  const CheckoutScreen({super.key, this.selectedItemIds});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  CustomerAddress? _selectedShippingAddress;
  String _selectedPayment = 'cod';
  bool _isPlacingOrder = false;
  bool _isLoadingSummary = false;
  bool _hasFetchedSummary = false;
  String? _errorMessage;

  CheckoutSummary? _summary;
  PlatformConfig? _platformConfig;
  bool _isLoadingConfig = true;
  bool _fonepayAvailable = false;

  final TextEditingController _couponController = TextEditingController();
  final TextEditingController _instructionsController = TextEditingController();
  String? _appliedCoupon;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadConfigAndSummary();
    });
  }

  @override
  void dispose() {
    _couponController.dispose();
    _instructionsController.dispose();
    super.dispose();
  }

  Future<void> _loadConfigAndSummary() async {
    setState(() => _isLoadingConfig = true);
    try {
      final apiClient = ref.read(apiClientProvider);
      try {
        final fonepayMethods = await PaymentRepository(PaymentApi(apiClient)).availableMethods();
        if (mounted) setState(() => _fonepayAvailable = fonepayMethods.any((m) => m.available));
      } catch (_) {}
      final platformService = PlatformService(apiClient);
      final config = await platformService.getConfig();
      if (mounted) {
        setState(() {
          _platformConfig = config;
          if (!config.checkout.codEnabled && config.checkout.khaltiEnabled) {
            _selectedPayment = 'khalti';
          } else if (!config.checkout.codEnabled &&
              config.checkout.esewaEnabled) {
            _selectedPayment = 'esewa';
          }
        });
      }
    } catch (_) {
      // Fallback default config if platform config fails
    } finally {
      if (mounted) setState(() => _isLoadingConfig = false);
    }

    final cartState = legacy_provider.Provider.of<CartProvider>(
      context,
      listen: false,
    );
    if (cartState.items.isEmpty) {
      await cartState.fetchCart();
    }
    await _fetchSummary();
  }

  List<CartItem> _getCheckoutItems(CartProvider cartState) {
    if (widget.selectedItemIds != null && widget.selectedItemIds!.isNotEmpty) {
      return cartState.items
          .where((e) => widget.selectedItemIds!.contains(e.id))
          .toList();
    }
    return cartState.items;
  }

  double _calculateSubtotal(List<CartItem> items) {
    double total = 0.0;
    for (final item in items) {
      total += item.totalPrice > 0
          ? item.totalPrice
          : (item.unitPrice * item.quantity);
    }
    return total;
  }

  Future<void> _fetchSummary() async {
    if (_isLoadingSummary) return;
    final cartState = legacy_provider.Provider.of<CartProvider>(
      context,
      listen: false,
    );
    final items = _getCheckoutItems(cartState);
    if (items.isEmpty) return;

    setState(() {
      _isLoadingSummary = true;
      _errorMessage = null;
    });

    try {
      final apiClient = ref.read(apiClientProvider);
      final checkoutService = CheckoutService(apiClient);
      final itemIds = items.map((e) => e.id).toList();

      final summary = await checkoutService.getSummary(
        itemIds,
        couponCode:
            _appliedCoupon ??
            (_couponController.text.trim().isNotEmpty
                ? _couponController.text.trim()
                : null),
      );

      if (mounted) {
        setState(() {
          _summary = summary;
          _hasFetchedSummary = true;
          _isLoadingSummary = false;
          if (summary.couponCode != null && summary.couponCode!.isNotEmpty) {
            _appliedCoupon = summary.couponCode;
            _couponController.text = summary.couponCode!;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = ApiClient.parseError(e);
          _isLoadingSummary = false;
          _hasFetchedSummary = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartState = legacy_provider.Provider.of<CartProvider>(context);
    final addressesAsync = ref.watch(addressListProvider);

    if (cartState.isLoading && cartState.items.isEmpty && !_hasFetchedSummary) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: kNavy,
              size: 18,
            ),
            onPressed: () => context.pop(),
          ),
          title: const Text(
            'Checkout',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: kNavy,
            ),
          ),
        ),
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primaryOrange),
        ),
      );
    }

    final checkoutItems = _getCheckoutItems(cartState);

    if (checkoutItems.isNotEmpty &&
        _summary == null &&
        !_isLoadingSummary &&
        !_hasFetchedSummary) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fetchSummary();
      });
    }

    if (checkoutItems.isEmpty && !_hasFetchedSummary) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: kNavy,
              size: 18,
            ),
            onPressed: () => context.pop(),
          ),
          title: const Text(
            'Checkout',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: kNavy,
            ),
          ),
        ),
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primaryOrange),
        ),
      );
    }

    if (checkoutItems.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: kNavy,
              size: 18,
            ),
            onPressed: () => context.pop(),
          ),
          title: const Text(
            'Checkout',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: kNavy,
            ),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.shopping_cart_outlined, size: 64, color: kMuted),
              const SizedBox(height: 12),
              const Text(
                'No items selected for checkout',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => context.pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryOrange,
                ),
                child: const Text(
                  'Return to Cart',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final displaySubtotal =
        _summary?.subtotal ?? _calculateSubtotal(checkoutItems);
    final displayTotal = _summary?.grandTotal ?? displaySubtotal;
    final displayDiscount = _summary?.discount ?? 0.0;
    final displayDelivery = _summary?.deliveryCharge ?? 0.0;
    final displayTax = _summary?.tax ?? 0.0;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: kNavy,
            size: 18,
          ),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Checkout',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: kNavy,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: kNavy),
            onPressed: _fetchSummary,
            tooltip: 'Refresh Summary',
          ),
        ],
      ),
      body: Scrollbar(
        thumbVisibility: true,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 1. Store-grouped items with each store's delivery terms
              _buildSectionTitle('Order Items (${checkoutItems.length})'),
              const SizedBox(height: 8),
              _buildStoreGroupedItems(checkoutItems),
              const SizedBox(height: 24),

              // 2. Shipping Address Section
              _buildSectionTitle(
                'Shipping Address',
                onActionTap: () async {
                  await context.push('/checkout/address/new');
                  ref.invalidate(addressListProvider);
                },
                actionText: 'Add New',
              ),
              const SizedBox(height: 8),
              addressesAsync.when(
                data: (list) {
                  if (list.isEmpty) return _buildAddAddressCta();
                  _selectedShippingAddress ??= list.firstWhere(
                    (e) => e.isDefault,
                    orElse: () => list.first,
                  );
                  return Column(
                    children: [
                      _buildAddressCard(_selectedShippingAddress!),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => _showAddressSelectorModal(list),
                          child: const Text(
                            'Change Shipping Address',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.primaryOrange,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
                loading: () => Container(
                  height: 70,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primaryOrange,
                  ),
                ),
                error: (e, s) => Text(
                  'Failed to load addresses: $e',
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              ),
              const SizedBox(height: 16),

              // 3. Payment Method Section
              _buildSectionTitle('Payment Method'),
              const SizedBox(height: 8),
              if (_isLoadingConfig)
                const SizedBox(
                  height: 60,
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else ...[
                if (_isCodAllowed())
                  _buildPaymentMethodOption(
                    id: 'cod',
                    title: 'Cash on Delivery (COD)',
                    subtitle: 'Pay with cash upon delivery',
                    icon: Icons.payments_outlined,
                  ),
                if (_isEsewaAllowed())
                  _buildPaymentMethodOption(
                    id: 'esewa',
                    title: 'eSewa Mobile Wallet',
                    subtitle: 'Pay securely via eSewa',
                    customIcon: paymentMethodIcon('esewa'),
                  ),
                if (_isKhaltiAllowed())
                  _buildPaymentMethodOption(
                    id: 'khalti',
                    title: 'Khalti Mobile Wallet',
                    subtitle: 'Pay securely via Khalti',
                    customIcon: paymentMethodIcon('khalti'),
                  ),
                if (_fonepayAvailable)
                  _buildPaymentMethodOption(
                    id: 'fonepay',
                    title: 'Fonepay',
                    subtitle: 'Dynamic QR or Checkout by Fonepay',
                    icon: Icons.qr_code_2,
                  ),
              ],
              const SizedBox(height: 24),

              // 4. Coupon Code Section
              _buildSectionTitle('Promo Code / Coupon'),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _couponController,
                      decoration: InputDecoration(
                        hintText: 'Enter coupon code',
                        hintStyle: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[400],
                        ),
                        fillColor: Colors.grey[50],
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _isLoadingSummary
                        ? null
                        : () {
                            setState(
                              () => _appliedCoupon = _couponController.text
                                  .trim(),
                            );
                            _fetchSummary();
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kNavy,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Apply'),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // 5. Instructions
              _buildSectionTitle('Delivery Instructions (Optional)'),
              const SizedBox(height: 8),
              TextField(
                controller: _instructionsController,
                decoration: InputDecoration(
                  hintText: 'e.g., Leave package with neighbor or call before delivery',
                  hintStyle: TextStyle(fontSize: 12, color: Colors.grey[400]),
                  fillColor: Colors.grey[50],
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 24),

              // 6. Price Breakdown Summary (Authoritative from Server with Fallback)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: _isLoadingSummary
                    ? const SizedBox(
                        height: 60,
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : Column(
                        children: [
                          _buildSummaryRow(
                            'Items Subtotal',
                            formatNPR(displaySubtotal),
                          ),
                          if (displayDiscount > 0) ...[
                            const SizedBox(height: 6),
                            _buildSummaryRow(
                              'Discount / Coupon',
                              '- ${formatNPR(displayDiscount)}',
                              isDiscount: true,
                            ),
                          ],
                          const SizedBox(height: 6),
                          _buildSummaryRow(
                            'Combined delivery charge',
                            displayDelivery > 0
                                ? formatNPR(displayDelivery)
                                : 'Free',
                          ),
                          if (displayTax > 0) ...[
                            const SizedBox(height: 6),
                            _buildSummaryRow('Tax', formatNPR(displayTax)),
                          ],
                          const Divider(height: 20),
                          _buildSummaryRow(
                            'Total Payable',
                            formatNPR(displayTotal),
                            isTotal: true,
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 8),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Total Amount',
                    style: TextStyle(fontSize: 11, color: kMuted),
                  ),
                  Text(
                    formatNPR(displayTotal),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryOrange,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              ElevatedButton(
                onPressed: _isPlacingOrder
                    ? null
                    : () => _handlePlaceOrder(checkoutItems),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryOrange,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(140, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: _isPlacingOrder
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Place Order',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isCodAllowed() {
    if (_platformConfig != null && !_platformConfig!.checkout.codEnabled)
      return false;
    if (_summary != null && _summary!.availablePaymentMethods.isNotEmpty) {
      return _summary!.availablePaymentMethods.contains('cod');
    }
    return true;
  }

  bool _isEsewaAllowed() {
    if (_platformConfig != null && !_platformConfig!.checkout.esewaEnabled)
      return false;
    if (_summary != null && _summary!.availablePaymentMethods.isNotEmpty) {
      return _summary!.availablePaymentMethods.contains('esewa');
    }
    return true;
  }

  bool _isKhaltiAllowed() {
    if (_platformConfig != null && !_platformConfig!.checkout.khaltiEnabled)
      return false;
    if (_summary != null && _summary!.availablePaymentMethods.isNotEmpty) {
      return _summary!.availablePaymentMethods.contains('khalti');
    }
    return true;
  }

  Widget _buildStoreGroupedItems(List<CartItem> items) {
    final groupedItems = <String, List<CartItem>>{};
    for (final item in items) {
      final storeId = item.store?.id.trim() ?? '';
      final storeName = item.storeName?.trim() ?? '';
      final groupKey = storeId.isNotEmpty
          ? 'id:$storeId'
          : storeName.isNotEmpty
          ? 'name:${storeName.toLowerCase()}'
          : 'unknown';
      groupedItems.putIfAbsent(groupKey, () => []).add(item);
    }

    final groups = groupedItems.values.toList();
    return Column(
      children: [
        for (final group in groups) ...[
          if (group != groups.first) const SizedBox(height: 12),
          _buildStoreOrderCard(group, groups.length),
        ],
      ],
    );
  }

  Widget _buildStoreOrderCard(List<CartItem> items, int storeCount) {
    final firstItem = items.first;
    final storeName = firstItem.storeName?.trim();
    final storeLabel = storeName == null || storeName.isEmpty
        ? 'Store'
        : storeName;
    final deliveryBreakdown = _findStoreDelivery(firstItem);
    final double? deliveryCharge =
        deliveryBreakdown?.deliveryCharge ??
        (_summary != null &&
                _summary!.deliveryByStore.isEmpty &&
                storeCount == 1
            ? _summary!.deliveryCharge
            : null);
    final isFreeDelivery = deliveryBreakdown?.isFree ?? deliveryCharge == 0;
    final deliveryLabel = _isLoadingSummary
        ? 'Calculating…'
        : _errorMessage != null
        ? 'Unavailable'
        : deliveryCharge == null
        ? 'Unavailable'
        : isFreeDelivery
        ? 'Free'
        : formatNPR(deliveryCharge);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.storefront_outlined,
                      size: 19,
                      color: AppColors.primaryOrange,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        storeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: kNavy,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'Delivery charge',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.secondaryText,
                          ),
                        ),
                        Text(
                          deliveryLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isFreeDelivery
                                ? Colors.green.shade700
                                : AppColors.darkText,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.event_outlined,
                      size: 15,
                      color: AppColors.secondaryText,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Estimated delivery: ${_estimatedDeliveryDateRange()}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0) const Divider(height: 1),
            _buildCheckoutItemTile(items[index]),
          ],
        ],
      ),
    );
  }

  Widget _buildCheckoutItemTile(CartItem item) {
    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: SizedBox(
          width: 48,
          height: 48,
          child: item.image != null && item.image!.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl: ApiClient.apiImage(item.image),
                  fit: BoxFit.cover,
                  placeholder: (context, url) =>
                      Container(color: Colors.grey[200]),
                  errorWidget: (context, url, error) =>
                      const Icon(Icons.image_outlined, size: 20),
                )
              : Container(
                  color: Colors.grey[200],
                  child: const Icon(Icons.image_outlined, size: 20),
                ),
        ),
      ),
      title: Text(
        item.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
      subtitle: Text(
        'Qty: ${item.quantity} × ${formatNPR(item.unitPrice)}',
        style: const TextStyle(fontSize: 11),
      ),
      trailing: Text(
        formatNPR(item.totalPrice),
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 13,
          color: AppColors.primaryOrange,
        ),
      ),
    );
  }

  StoreDeliveryBreakdown? _findStoreDelivery(CartItem item) {
    final summary = _summary;
    if (summary == null) return null;

    final storeId = item.store?.id.trim() ?? '';
    if (storeId.isNotEmpty) {
      for (final breakdown in summary.deliveryByStore) {
        if (breakdown.storeId == storeId) return breakdown;
      }
    }

    final storeName = (item.storeName ?? '').trim().toLowerCase();
    if (storeName.isNotEmpty) {
      for (final breakdown in summary.deliveryByStore) {
        if (breakdown.storeName.trim().toLowerCase() == storeName) {
          return breakdown;
        }
      }
    }
    return null;
  }

  String _estimatedDeliveryDateRange() {
    final now = DateTime.now();
    final start = now.add(const Duration(days: kEstimatedDeliveryMinDays));
    final end = now.add(const Duration(days: kEstimatedDeliveryMaxDays));
    if (start.year == end.year) {
      if (start.month == end.month) {
        return '${DateFormat('MMM d').format(start)}–${DateFormat('d, yyyy').format(end)}';
      }
      return '${DateFormat('MMM d').format(start)}–${DateFormat('MMM d, yyyy').format(end)}';
    }
    return '${DateFormat('MMM d, yyyy').format(start)} – ${DateFormat('MMM d, yyyy').format(end)}';
  }

  Widget _buildSectionTitle(
    String title, {
    VoidCallback? onActionTap,
    String? actionText,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: kNavy,
          ),
        ),
        if (onActionTap != null && actionText != null)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onActionTap,
            child: Text(
              actionText,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryOrange,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAddAddressCta() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        await context.push('/checkout/address/new');
        ref.invalidate(addressListProvider);
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.orange.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.primaryOrange.withValues(alpha: 0.4),
            style: BorderStyle.solid,
          ),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_location_alt_outlined,
              color: AppColors.primaryOrange,
            ),
            SizedBox(width: 8),
            Text(
              'Add Shipping Address',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.primaryOrange,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddressCard(CustomerAddress addr) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primaryOrange.withValues(alpha: 0.5),
        ),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 4),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.location_on,
            color: AppColors.primaryOrange,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      addr.fullName ?? 'Customer',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'SHIPPING',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: kMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  addr.phone,
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
                const SizedBox(height: 2),
                Text(
                  addr.fullDisplayAddress,
                  style: const TextStyle(fontSize: 12, color: kInk),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAddressSelectorModal(List<CustomerAddress> addresses) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Select Shipping Address',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: kNavy,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.separated(
                itemCount: addresses.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final addr = addresses[i];
                  return InkWell(
                    onTap: () {
                      setState(() {
                        _selectedShippingAddress = addr;
                      });
                      Navigator.pop(ctx);
                      _fetchSummary();
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            addr.fullName ?? 'Address',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            addr.fullDisplayAddress,
                            style: const TextStyle(fontSize: 12, color: kMuted),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentMethodOption({
    required String id,
    required String title,
    required String subtitle,
    IconData? icon,
    Widget? customIcon,
  }) {
    final isSelected = _selectedPayment == id;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _selectedPayment = id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primaryOrange.withValues(alpha: 0.04)
              : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.primaryOrange : Colors.grey.shade200,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Radio<String>(
              value: id,
              groupValue: _selectedPayment,
              activeColor: AppColors.primaryOrange,
              onChanged: (val) {
                if (val != null) setState(() => _selectedPayment = val);
              },
            ),
            if (customIcon != null) ...[
              customIcon,
              const SizedBox(width: 12),
            ] else if (icon != null) ...[
              Icon(icon, color: isSelected ? AppColors.primaryOrange : kNavy),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: kNavy,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(
    String label,
    String value, {
    bool isTotal = false,
    bool isDiscount = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isTotal ? 14 : 12,
            fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
            color: isTotal ? kNavy : kMuted,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isTotal ? 16 : 12,
            fontWeight: isTotal ? FontWeight.bold : FontWeight.w600,
            color: isTotal
                ? AppColors.primaryOrange
                : (isDiscount ? Colors.green.shade700 : kNavy),
          ),
        ),
      ],
    );
  }

  Future<void> _handlePlaceOrder(List<CartItem> items) async {
    if (_selectedShippingAddress == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select or add a delivery address.'),
        ),
      );
      return;
    }

    setState(() {
      _isPlacingOrder = true;
      _errorMessage = null;
    });

    try {
      final cartItemIds = items.map((e) => e.id).toList();
      final checkoutService = CheckoutService(ref.read(apiClientProvider));

      // 1. Create Checkout Session
      final sessionData = await checkoutService.createSession(
        shippingAddressId: _selectedShippingAddress!.id,
        paymentMethod: _selectedPayment,
        itemIds: cartItemIds,
        couponCode: _appliedCoupon,
      );

      final sessionId = sessionData['id']?.toString() ?? '';
      if (sessionId.isEmpty) {
        throw Exception('Invalid checkout session ID received from server.');
      }

      // 2. Place Order using Checkout Session ID
      final order = await checkoutService.placeOrder(
        checkoutSessionId: sessionId,
        customerNotes: _instructionsController.text.trim().isNotEmpty
            ? _instructionsController.text.trim()
            : null,
      );

      if (mounted) {
        legacy_provider.Provider.of<CartProvider>(
          context,
          listen: false,
        ).fetchCart();
        ref.invalidate(productDetailProvider);
        ref.invalidate(allProductsProvider);
        ref.invalidate(featuredProductsProvider);
        ref.invalidate(productListProvider);
        ref.invalidate(orderListProvider);
        ref.invalidate(pendingReviewsProvider);
        ref.invalidate(customerReviewsProvider);
      }

      if (_selectedPayment == 'cod') {
        if (mounted) {
          context.go('/checkout/success', extra: order);
        }
        return;
      }

      if (_selectedPayment == 'fonepay') {
        if (mounted) {
          Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => PaymentMethodScreen(
              orderId: order.id,
              amount: order.grandTotal.toStringAsFixed(2),
              repository: PaymentRepository(PaymentApi(ref.read(apiClientProvider))),
            ),
          ));
        }
        return;
      }

      // 3. Initiate Online Payment (eSewa / Khalti)
      Map<String, dynamic>? paymentData;
      try {
        paymentData = await checkoutService.initiatePayment(
          orderId: order.id,
          method: _selectedPayment,
        );
      } catch (e) {
        if (mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
              title: const Text('Order Placed - Payment Pending'),
              content: Text(
                'Your order #${order.orderNumber} has been saved, but payment initiation encountered an issue:\n${ApiClient.parseError(e)}\n\nYou can retry payment anytime from your order details.',
              ),
              actions: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryOrange,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    context.go('/orders/${order.id}');
                  },
                  child: const Text('View Order Details'),
                ),
              ],
            ),
          );
        }
        return;
      }

      final paymentUrl =
          paymentData['payment_title']?.toString() ??
          paymentData['payment_url']?.toString();
      final paymentForm = paymentData['payment_form'] is Map
          ? paymentData['payment_form'] as Map<String, dynamic>
          : null;

      if (mounted) {
        if (paymentUrl != null || paymentForm != null) {
          context.push(
            '/checkout/payment',
            extra: {
              'orderId': order.id,
              'method': _selectedPayment,
              'paymentUrl': paymentUrl,
              'paymentForm': paymentForm,
            },
          );
        } else {
          context.go('/orders/${order.id}');
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = ApiClient.parseError(e);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_errorMessage!), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPlacingOrder = false);
      }
    }
  }
}
