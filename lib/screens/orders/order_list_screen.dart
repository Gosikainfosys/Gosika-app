import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../models/order.dart';
import '../../providers/order_provider.dart';

class OrderListScreen extends ConsumerStatefulWidget {
  const OrderListScreen({super.key});

  @override
  ConsumerState<OrderListScreen> createState() => _OrderListScreenState();
}

class _OrderListScreenState extends ConsumerState<OrderListScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _debounceTimer;
  String _searchQuery = '';
  String? _selectedStatus;
  DateTimeRange? _selectedDateRange;

  static const List<String> _quickStatusLabels = [
    'All',
    'Processing',
    'Shipped',
    'Delivered',
    'Cancelled',
  ];
  static const List<String?> _quickStatuses = [
    null,
    'processing',
    'out_for_delivery',
    'delivered',
    'cancelled',
  ];
  static const List<({String label, String? value})> _statusOptions = [
    (label: 'All statuses', value: null),
    (label: 'Pending', value: 'pending'),
    (label: 'Confirmed', value: 'confirmed'),
    (label: 'Processing', value: 'processing'),
    (label: 'Shipped / in transit', value: 'out_for_delivery'),
    (label: 'Delivered', value: 'delivered'),
    (label: 'Completed', value: 'completed'),
    (label: 'Cancelled', value: 'cancelled'),
  ];

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(
      const Duration(milliseconds: 500),
      () => _applySearch(value),
    );
  }

  void _submitSearch(String value) {
    _debounceTimer?.cancel();
    _applySearch(value);
  }

  void _applySearch(String value) {
    if (!mounted) return;
    setState(() => _searchQuery = value.trim());
  }

  void _clearSearch() {
    _searchController.clear();
    _debounceTimer?.cancel();
    _applySearch('');
  }

  void _showFilterSheet() {
    var pendingStatus = _selectedStatus;
    var pendingDateRange = _selectedDateRange;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Filter orders',
                        style: TextStyle(
                          color: AppColors.darkText,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Close filters',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Order status',
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: pendingStatus ?? '',
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: AppColors.creamBackground,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: _statusOptions
                      .map(
                        (option) => DropdownMenuItem<String>(
                          value: option.value ?? '',
                          child: Text(option.label),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setSheetState(
                    () => pendingStatus = value == null || value.isEmpty
                        ? null
                        : value,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Order date',
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 1)),
                      initialDateRange: pendingDateRange,
                      builder: (context, child) => Theme(
                        data: Theme.of(context).copyWith(
                          colorScheme: const ColorScheme.light(
                            primary: AppColors.primaryOrange,
                            onPrimary: Colors.white,
                            onSurface: AppColors.darkText,
                          ),
                        ),
                        child: child!,
                      ),
                    );
                    if (picked != null) {
                      setSheetState(() => pendingDateRange = picked);
                    }
                  },
                  icon: const Icon(Icons.calendar_today_outlined, size: 17),
                  label: Text(
                    pendingDateRange == null
                        ? 'Choose date range'
                        : _formatDateRange(pendingDateRange!),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => setSheetState(() {
                        pendingStatus = null;
                        pendingDateRange = null;
                      }),
                      child: const Text('Clear filters'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () {
                        setState(() {
                          _selectedStatus = pendingStatus;
                          _selectedDateRange = pendingDateRange;
                        });
                        Navigator.pop(sheetContext);
                      },
                      child: const Text('Apply filters'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String get _formattedDateRangeText {
    if (_selectedDateRange == null) return 'Date Range';
    return _formatDateRange(_selectedDateRange!);
  }

  String _formatDateRange(DateTimeRange range) {
    final start = range.start;
    final end = range.end;
    if (start.year == end.year) {
      return '${DateFormat('MMM dd').format(start)} – ${DateFormat('MMM dd').format(end)}';
    } else {
      return '${DateFormat('MMM dd, yyyy').format(start)} – ${DateFormat('MMM dd, yyyy').format(end)}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = OrderFilter(
      status: _selectedStatus,
      search: _searchQuery.isNotEmpty ? _searchQuery : null,
      dateFrom: _selectedDateRange == null
          ? null
          : DateFormat('yyyy-MM-dd').format(_selectedDateRange!.start),
      dateTo: _selectedDateRange == null
          ? null
          : DateFormat('yyyy-MM-dd').format(_selectedDateRange!.end),
    );

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: AppColors.creamBackground,
        elevation: 0,
        centerTitle: true,
        leadingWidth: 58,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: IconButton(
            tooltip: 'Back',
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/account');
              }
            },
            style: IconButton.styleFrom(
              backgroundColor: AppColors.white,
              shape: const CircleBorder(),
              side: const BorderSide(color: AppColors.border),
            ),
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
          ),
        ),
        title: const Text(
          'My Orders',
          style: TextStyle(
            color: AppColors.darkText,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              tooltip: 'Search orders',
              onPressed: () => _searchFocusNode.requestFocus(),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.white,
                shape: const CircleBorder(),
                side: const BorderSide(color: AppColors.border),
              ),
              icon: const Icon(Icons.search_rounded, size: 20),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: AppColors.border.withValues(alpha: 0.7),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x08000000),
                    blurRadius: 10,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                onChanged: (value) {
                  setState(() {});
                  _onSearchChanged(value);
                },
                onSubmitted: _submitSearch,
                textInputAction: TextInputAction.search,
                textAlignVertical: TextAlignVertical.center,
                style: const TextStyle(fontSize: 14, color: AppColors.darkText),
                decoration: InputDecoration(
                  hintText: 'Search by order ID or item...',
                  hintStyle: const TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 13,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.secondaryText,
                    size: 20,
                  ),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_searchController.text.isNotEmpty)
                        IconButton(
                          tooltip: 'Clear search',
                          onPressed: _clearSearch,
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 48,
                            height: 48,
                          ),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                      IconButton(
                        tooltip: 'Filter orders',
                        onPressed: _showFilterSheet,
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 48,
                          height: 48,
                        ),
                        icon: const Icon(
                          Icons.tune_rounded,
                          color: AppColors.primaryOrange,
                          size: 19,
                        ),
                      ),
                    ],
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
              itemCount: _quickStatusLabels.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final status = _quickStatuses[index];
                final isSelected = _selectedStatus == status;
                return ChoiceChip(
                  label: Text(_quickStatusLabels[index]),
                  selected: isSelected,
                  onSelected: (_) => setState(() => _selectedStatus = status),
                  selectedColor: AppColors.primaryOrange,
                  backgroundColor: AppColors.white,
                  side: BorderSide(
                    color: isSelected
                        ? AppColors.primaryOrange
                        : AppColors.border,
                  ),
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : AppColors.darkText,
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
                  showCheckmark: false,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                );
              },
            ),
          ),
          if (_selectedDateRange != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: InputChip(
                  avatar: const Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: AppColors.primaryOrange,
                  ),
                  label: Text(_formattedDateRangeText),
                  onDeleted: () => setState(() => _selectedDateRange = null),
                  deleteIconColor: AppColors.primaryOrange,
                  backgroundColor: AppColors.paleOrange,
                  side: BorderSide.none,
                  labelStyle: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 11,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          Expanded(child: _OrderListContent(filter: filter)),
        ],
      ),
    );
  }
}

class _OrderListContent extends ConsumerStatefulWidget {
  final OrderFilter filter;
  const _OrderListContent({required this.filter});

  @override
  ConsumerState<_OrderListContent> createState() => _OrderListContentState();
}

class _OrderListContentState extends ConsumerState<_OrderListContent> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(orderListProvider(widget.filter).notifier).fetchNextPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(orderListProvider(widget.filter));

    if (state.isLoading && state.orders.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primaryOrange),
      );
    }

    if (state.error != null && state.orders.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 52,
                color: AppColors.secondaryText,
              ),
              const SizedBox(height: 12),
              const Text(
                'Could not load your orders',
                style: TextStyle(
                  color: AppColors.darkText,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                state.error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => ref
                    .read(orderListProvider(widget.filter).notifier)
                    .fetchOrders(),
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.orders.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primaryOrange,
        onRefresh: () =>
            ref.read(orderListProvider(widget.filter).notifier).fetchOrders(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 100),
            Center(
              child: Column(
                children: [
                  Icon(
                    Icons.assignment_outlined,
                    size: 70,
                    color: Colors.grey[300],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'No orders found',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: kNavy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Try adjusting your search or date filter.',
                    style: TextStyle(color: kMuted, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primaryOrange,
      onRefresh: () =>
          ref.read(orderListProvider(widget.filter).notifier).fetchOrders(),
      child: ListView.separated(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: state.orders.length + (state.isFetchingMore ? 1 : 0),
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index == state.orders.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: CircularProgressIndicator(
                  color: AppColors.primaryOrange,
                ),
              ),
            );
          }
          final order = state.orders[index];
          return _OrderCard(order: order);
        },
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Order order;
  const _OrderCard({required this.order});

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor(order.status);
    final totalItems = order.items.fold<int>(
      0,
      (sum, item) => sum + item.quantity,
    );
    final firstItem = order.items.isNotEmpty ? order.items.first : null;
    final itemTotal = firstItem == null
        ? 0.0
        : firstItem.lineTotal > 0
        ? firstItem.lineTotal
        : firstItem.unitPrice * firstItem.quantity;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.lightPeach),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Order #${order.orderNumber}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _formatStatus(order.status),
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _formatDate(order.placedAt),
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontSize: 12,
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: AppColors.lightPeach),
          ),
          if (firstItem != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 68,
                    height: 68,
                    color: AppColors.creamBackground,
                    child: firstItem.image == null || firstItem.image!.isEmpty
                        ? const Icon(
                            Icons.shopping_bag_outlined,
                            color: AppColors.secondaryText,
                            size: 26,
                          )
                        : CachedNetworkImage(
                            imageUrl: firstItem.image!,
                            fit: BoxFit.cover,
                            errorWidget: (context, url, error) => const Icon(
                              Icons.shopping_bag_outlined,
                              color: AppColors.secondaryText,
                              size: 26,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        firstItem.productName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.darkText,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Qty: ${firstItem.quantity}${firstItem.variantName == null || firstItem.variantName!.isEmpty ? '' : ' - ${firstItem.variantName}'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        formatNPR(itemTotal),
                        style: const TextStyle(
                          color: AppColors.darkText,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          else
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Order items are unavailable.',
                style: TextStyle(color: AppColors.secondaryText, fontSize: 12),
              ),
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: AppColors.lightPeach),
          ),
          Text.rich(
            TextSpan(
              style: const TextStyle(
                color: AppColors.secondaryText,
                fontSize: 12,
              ),
              children: [
                TextSpan(
                  text:
                      '$totalItems item${totalItems == 1 ? '' : 's'}  -  Total: ',
                ),
                TextSpan(
                  text: formatNPR(order.grandTotal),
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.push('/orders/${order.id}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.darkText,
                    side: const BorderSide(color: AppColors.border),
                    minimumSize: const Size.fromHeight(42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  child: const Text('View Details'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => context.push('/orders/${order.id}/tracking'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryOrange,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  child: const Text('Track Order'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatStatus(String status) {
    switch (status.toLowerCase()) {
      case 'out_for_delivery':
        return 'In Transit';
      case 'ready_for_pickup':
        return 'Ready for Pickup';
      default:
        return status
            .split('_')
            .map(
              (word) => word.isEmpty
                  ? word
                  : '${word[0].toUpperCase()}${word.substring(1)}',
            )
            .join(' ');
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'confirmed':
      case 'accepted':
        return Colors.blue;
      case 'processing':
      case 'preparing':
        return Colors.purple;
      case 'ready_for_pickup':
      case 'picked_up':
        return Colors.indigo;
      case 'out_for_delivery':
        return Colors.amber.shade800;
      case 'delivered':
      case 'completed':
        return Colors.green;
      case 'cancelled':
      case 'rejected':
      case 'failed':
        return Colors.red;
      case 'returned':
      case 'refunded':
        return Colors.teal;
      default:
        return kNavy;
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'N/A';
    return DateFormat('MMM d, yyyy • h:mm a').format(date);
  }
}
