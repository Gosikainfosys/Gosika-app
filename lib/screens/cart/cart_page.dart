import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' as Consumer;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/cart_item.dart';
import '../../models/order.dart';
import '../../providers/address_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../services/checkout_service.dart';

class CartPage extends Consumer.ConsumerStatefulWidget {
  const CartPage({super.key});

  @override
  Consumer.ConsumerState<CartPage> createState() => _CartPageState();
}

class _CartPageState extends Consumer.ConsumerState<CartPage> {
  final Set<String> _loadingItems = {};
  final Set<String> _selectedItemIds = {};
  final TextEditingController _promoController = TextEditingController();
  bool _initializedSelection = false;
  String? _appliedPromoCode;
  String? _summaryRequestKey;
  Future<CheckoutSummary>? _summaryFuture;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<CartProvider>().fetchCart().then((_) {
          _selectAll(context.read<CartProvider>().items);
        });
      }
    });
  }

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  void _selectAll(List<CartItem> items) {
    setState(() {
      _selectedItemIds.clear();
      for (var item in items) {
        _selectedItemIds.add(item.id);
      }
      _initializedSelection = true;
    });
  }

  Future<CheckoutSummary>? _getSummaryFuture(
    List<CartItem> cartItems, {
    required bool isAuthenticated,
  }) {
    final selectedItems = cartItems
        .where((item) => _selectedItemIds.contains(item.id))
        .toList();
    if (!isAuthenticated || selectedItems.isEmpty) return null;

    final selectedItemKeys =
        selectedItems
            .map((item) => '${item.id}:${item.quantity}:${item.totalPrice}')
            .toList()
          ..sort();
    final requestKey =
        '${selectedItemKeys.join(',')}|${_appliedPromoCode ?? ''}';
    if (requestKey != _summaryRequestKey) {
      _summaryRequestKey = requestKey;
      _summaryFuture = CheckoutService(ref.read(apiClientProvider)).getSummary(
        selectedItems.map((item) => item.id).toList(),
        couponCode: _appliedPromoCode,
      );
    }

    return _summaryFuture;
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final authState = ref.watch(authProvider);

    if (_initializedSelection) {
      _selectedItemIds.removeWhere((id) => !cart.items.any((i) => i.id == id));
    }

    final double selectedSubtotal = cart.items
        .where((i) => _selectedItemIds.contains(i.id))
        .fold(0.0, (sum, i) => sum + i.totalPrice);

    final summaryFuture = _getSummaryFuture(
      cart.items,
      isAuthenticated: authState.isAuthenticated,
    );

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Custom Top App Bar (Back Button, "My Cart" Title + Pill Badge, More Button)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Back Button
                  GestureDetector(
                    onTap: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/');
                      }
                    },
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: AppColors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x12000000),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: AppColors.darkText,
                        size: 20,
                      ),
                    ),
                  ),

                  // Title & Item Count Pill
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'My Cart',
                        style: AppTextStyles.heading2.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.darkText,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.paleOrange,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.primaryOrange.withValues(
                              alpha: 0.3,
                            ),
                          ),
                        ),
                        child: Text(
                          '${cart.itemCount} Items',
                          style: const TextStyle(
                            color: AppColors.primaryOrange,
                            fontWeight: FontWeight.bold,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Options Popup Button (Clear Cart, Select/Deselect All)
                  PopupMenuButton<String>(
                    onSelected: (val) {
                      if (val == 'clear') {
                        _confirmClear();
                      } else if (val == 'select_all') {
                        _selectAll(cart.items);
                      } else if (val == 'deselect_all') {
                        setState(() => _selectedItemIds.clear());
                      }
                    },
                    itemBuilder: (ctx) => [
                      if (_selectedItemIds.length == cart.items.length)
                        const PopupMenuItem(
                          value: 'deselect_all',
                          child: Text(
                            'Deselect All',
                            style: TextStyle(fontSize: 13),
                          ),
                        )
                      else
                        const PopupMenuItem(
                          value: 'select_all',
                          child: Text(
                            'Select All',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                      const PopupMenuItem(
                        value: 'clear',
                        child: Text(
                          'Clear Cart',
                          style: TextStyle(color: Colors.red, fontSize: 13),
                        ),
                      ),
                    ],
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: AppColors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x12000000),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.more_horiz_rounded,
                        color: AppColors.darkText,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2. Fixed Top Delivery Address Banner
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: _buildDeliveryBannerCard(),
            ),
            const SizedBox(height: 6),

            // 3. ONLY SCROLLABLE AREA: Cart Items List
            Expanded(
              child: cart.isLoading && cart.items.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primaryOrange,
                      ),
                    )
                  : cart.error != null && cart.items.isEmpty
                  ? _buildError(cart.error!)
                  : cart.items.isEmpty
                  ? _buildEmpty()
                  : RefreshIndicator(
                      color: AppColors.primaryOrange,
                      onRefresh: () async {
                        await context.read<CartProvider>().fetchCart();
                        if (mounted)
                          _selectAll(context.read<CartProvider>().items);
                      },
                      child: Scrollbar(
                        thumbVisibility: true,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          itemCount: cart.items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (ctx, i) => _buildItem(cart.items[i]),
                        ),
                      ),
                    ),
            ),

            // 4. FIXED BOTTOM SECTION: Promo Code, Order Summary & Checkout Button
            if (cart.items.isNotEmpty)
              Container(
                padding: const EdgeInsets.fromLTRB(
                  16,
                  10,
                  16,
                  82,
                ), // Bottom padding clears floating bottom nav
                decoration: BoxDecoration(
                  color: AppColors.creamBackground,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Promo Code Input Box
                    _buildPromoCodeCard(),
                    const SizedBox(height: 10),

                    // Order Summary Card
                    _buildOrderSummaryCard(
                      subtotal: selectedSubtotal,
                      summaryFuture: summaryFuture,
                      isAuthenticated: authState.isAuthenticated,
                      isAuthLoading: authState.isLoading,
                      hasSelectedItems: _selectedItemIds.isNotEmpty,
                    ),
                    const SizedBox(height: 10),

                    // Proceed to Checkout Action Button
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryOrange,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        onPressed: _selectedItemIds.isEmpty
                            ? null
                            : () {
                                context.push(
                                  '/checkout',
                                  extra: {
                                    'selectedItemIds': _selectedItemIds
                                        .toList(),
                                  },
                                );
                              },
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Proceed to Checkout',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveryBannerCard() {
    return Consumer.Consumer(
      builder: (context, ref, child) {
        final addressAsync = ref.watch(addressListProvider);
        final authState = ref.watch(authProvider);

        String titleLine = 'Delivering to Kathmandu, Nepal';
        String subtitleLine = 'Sital Mahato, New Baneshwor';

        if (authState.isAuthenticated && authState.user != null) {
          final u = authState.user!;
          if (u.fullName.isNotEmpty) subtitleLine = u.fullName;
        }

        if (addressAsync.value != null && addressAsync.value!.isNotEmpty) {
          final addresses = addressAsync.value!;
          final defaultAddr = addresses.firstWhere(
            (a) => a.isDefault,
            orElse: () => addresses.first,
          );
          final cityStr =
              defaultAddr.municipality?.name ??
              defaultAddr.district?.name ??
              defaultAddr.addressLine1;
          final stateStr =
              defaultAddr.province?.name ??
              defaultAddr.country?.name ??
              'Nepal';
          if (cityStr.isNotEmpty)
            titleLine = 'Delivering to $cityStr, $stateStr';
          if (defaultAddr.addressLine1.isNotEmpty)
            subtitleLine =
                '${defaultAddr.fullName}, ${defaultAddr.addressLine1}';
        }

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.paleOrange,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.lightPeach, width: 1.0),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.8),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.location_on_outlined,
                  color: AppColors.primaryOrange,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            titleLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                              color: AppColors.darkText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppColors.darkText,
                          size: 16,
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitleLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => context.push('/addresses'),
                child: const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Text(
                    'Change',
                    style: TextStyle(
                      color: AppColors.primaryOrange,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildItem(CartItem item) {
    final isLoading = _loadingItems.contains(item.id);
    final isSelected = _selectedItemIds.contains(item.id);

    return Dismissible(
      key: ValueKey('cart_page_item_${item.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: Colors.red.shade600,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.delete_outline_rounded, color: Colors.white, size: 24),
            SizedBox(height: 2),
            Text(
              'Delete',
              style: TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
      onDismissed: (_) {
        setState(() => _selectedItemIds.remove(item.id));
        context.read<CartProvider>().removeItem(item.id);
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppColors.lightPeach
                : AppColors.border.withValues(alpha: 0.6),
            width: 1.0,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C000000),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Checkbox for selection
            SizedBox(
              width: 28,
              height: 28,
              child: Checkbox(
                value: isSelected,
                activeColor: AppColors.primaryOrange,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                onChanged: (val) {
                  setState(() {
                    if (val == true) {
                      _selectedItemIds.add(item.id);
                    } else {
                      _selectedItemIds.remove(item.id);
                    }
                  });
                },
              ),
            ),
            const SizedBox(width: 6),

            // Product Thumbnail Image
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 72,
                height: 72,
                child: item.image != null && item.image!.trim().isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: ApiClient.apiImage(item.image),
                        fit: BoxFit.cover,
                        placeholder: (_, __) =>
                            Container(color: Colors.grey[100]),
                        errorWidget: (_, __, ___) => _placeholder(),
                      )
                    : _placeholder(),
              ),
            ),
            const SizedBox(width: 12),

            // Product Details & Actions
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: AppColors.darkText,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _remove(item.id),
                        child: const Padding(
                          padding: EdgeInsets.only(left: 4),
                          child: Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.secondaryText,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),

                  if (item.variantName != null && item.variantName!.isNotEmpty)
                    Text(
                      item.variantName!,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.secondaryText,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),

                  const SizedBox(height: 8),

                  // Price & Stepper Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        formatNPR(item.totalPrice),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.darkText,
                          fontSize: 14.5,
                        ),
                      ),

                      // Stepper Controls
                      Container(
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppColors.paleOrange,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.lightPeach,
                            width: 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: isLoading
                                  ? null
                                  : () => item.quantity > 1
                                        ? _update(item.id, item.quantity - 1)
                                        : _remove(item.id),
                              borderRadius: BorderRadius.circular(6),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                child: Icon(
                                  Icons.remove,
                                  size: 14,
                                  color: AppColors.darkText,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 24,
                              child: Center(
                                child: isLoading
                                    ? const SizedBox(
                                        width: 12,
                                        height: 12,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.primaryOrange,
                                        ),
                                      )
                                    : Text(
                                        '${item.quantity}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12.5,
                                          color: AppColors.darkText,
                                        ),
                                      ),
                              ),
                            ),
                            InkWell(
                              onTap: isLoading
                                  ? null
                                  : () => _update(item.id, item.quantity + 1),
                              borderRadius: BorderRadius.circular(6),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                child: Icon(
                                  Icons.add,
                                  size: 14,
                                  color: AppColors.darkText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      width: 72,
      height: 72,
      color: Colors.grey[100],
      child: const Icon(Icons.image_outlined, color: Colors.grey),
    );
  }

  Widget _buildPromoCodeCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.local_offer_outlined,
            color: AppColors.secondaryText,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _promoController,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.darkText,
                fontSize: 12.5,
              ),
              decoration: const InputDecoration(
                hintText: 'Enter promo code',
                hintStyle: TextStyle(
                  fontSize: 12,
                  color: AppColors.secondaryText,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 6),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryOrange,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              minimumSize: const Size(60, 32),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: 0,
            ),
            onPressed: () {
              final promoCode = _promoController.text.trim();
              setState(() {
                _appliedPromoCode = promoCode.isEmpty ? null : promoCode;
                _summaryRequestKey = null;
              });
            },
            child: const Text(
              'Apply',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderSummaryCard({
    required double subtotal,
    required Future<CheckoutSummary>? summaryFuture,
    required bool isAuthenticated,
    required bool isAuthLoading,
    required bool hasSelectedItems,
  }) {
    if (!hasSelectedItems || !isAuthenticated) {
      final message = !hasSelectedItems
          ? 'Select items to calculate'
          : isAuthLoading
          ? 'Checking account…'
          : 'Sign in to calculate';
      return _buildOrderSummaryContent(
        subtotal: subtotal,
        statusMessage: message,
      );
    }

    if (summaryFuture == null) {
      return _buildOrderSummaryContent(
        subtotal: subtotal,
        statusMessage: 'Calculating…',
      );
    }

    return FutureBuilder<CheckoutSummary>(
      future: summaryFuture,
      builder: (context, snapshot) {
        final isLoading = snapshot.connectionState != ConnectionState.done;
        final summary = isLoading || snapshot.hasError ? null : snapshot.data;
        final error = snapshot.hasError
            ? snapshot.error.toString().replaceFirst('Exception: ', '')
            : null;

        return _buildOrderSummaryContent(
          subtotal: subtotal,
          summary: summary,
          statusMessage: isLoading ? 'Calculating…' : 'Unavailable',
          error: error,
        );
      },
    );
  }

  Widget _buildOrderSummaryContent({
    required double subtotal,
    CheckoutSummary? summary,
    String? statusMessage,
    String? error,
  }) {
    final deliveryCharge = summary?.deliveryCharge;
    final deliveryLabel = deliveryCharge == null
        ? statusMessage ?? 'Unavailable'
        : deliveryCharge > 0
        ? formatNPR(deliveryCharge)
        : 'Free';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.paleOrange,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.lightPeach, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Order Summary',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
              color: AppColors.darkText,
            ),
          ),
          const SizedBox(height: 8),
          _buildSummaryRow(
            'Subtotal',
            formatNPR(summary?.subtotal ?? subtotal),
          ),
          if (summary != null && summary.discount > 0) ...[
            const SizedBox(height: 5),
            _buildSummaryRow(
              'Discount',
              '-${formatNPR(summary.discount)}',
              isDiscount: true,
            ),
          ],
          const SizedBox(height: 5),
          _buildSummaryRow('Combined delivery charge', deliveryLabel),
          if (summary != null) ...[
            ...summary.deliveryByStore.map(
              (store) => Padding(
                padding: const EdgeInsets.only(left: 12, top: 3),
                child: _buildSummaryRow(
                  store.storeName,
                  store.isFree ? 'Free' : formatNPR(store.deliveryCharge),
                  isDiscount: store.isFree,
                ),
              ),
            ),
            if (summary.tax > 0) ...[
              const SizedBox(height: 5),
              _buildSummaryRow('Tax', formatNPR(summary.tax)),
            ],
          ],
          if (error != null) ...[
            const SizedBox(height: 6),
            Text(
              'Could not calculate totals: $error',
              style: const TextStyle(color: AppColors.errorRed, fontSize: 11),
            ),
          ],
          const SizedBox(height: 8),
          const Divider(height: 1, color: AppColors.lightPeach, thickness: 1),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total Amount',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: AppColors.darkText,
                ),
              ),
              Text(
                summary == null
                    ? statusMessage ?? 'Unavailable'
                    : formatNPR(summary.grandTotal),
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                  color: summary == null
                      ? AppColors.secondaryText
                      : AppColors.darkText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Estimated delivery: $kEstimatedDeliveryMinDays-$kEstimatedDeliveryMaxDays days after the order date.',
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(
    String label,
    String value, {
    bool isDiscount = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.secondaryText,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: isDiscount ? const Color(0xFF22C55E) : AppColors.darkText,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.shopping_cart_outlined, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 16),
          const Text(
            'Your cart is empty',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.darkText,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Add items to get started shopping!',
            style: TextStyle(color: AppColors.secondaryText, fontSize: 14),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryOrange,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            onPressed: () => context.go('/'),
            child: const Text('Browse Products'),
          ),
        ],
      ),
    );
  }

  Widget _buildError(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 60, color: Colors.red[300]),
            const SizedBox(height: 16),
            const Text(
              'Failed to load cart',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.darkText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.secondaryText,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryOrange,
                foregroundColor: Colors.white,
              ),
              onPressed: () => context.read<CartProvider>().fetchCart(),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _update(String itemId, int quantity) async {
    setState(() => _loadingItems.add(itemId));
    try {
      await context.read<CartProvider>().updateQuantity(itemId, quantity);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingItems.remove(itemId));
    }
  }

  Future<void> _remove(String itemId) async {
    try {
      setState(() => _selectedItemIds.remove(itemId));
      await context.read<CartProvider>().removeItem(itemId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Failed to remove item')));
      }
    }
  }

  Future<void> _confirmClear() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Cart'),
        content: const Text('Remove all items from your cart?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      setState(() => _selectedItemIds.clear());
      context.read<CartProvider>().clearCart();
    }
  }
}
