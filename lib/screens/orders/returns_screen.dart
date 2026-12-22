import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../models/return_model.dart';
import '../../providers/order_provider.dart';
import '../../providers/return_provider.dart';
import 'eligible_return_orders_section.dart';

class ReturnsScreen extends ConsumerStatefulWidget {
  const ReturnsScreen({super.key});

  @override
  ConsumerState<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends ConsumerState<ReturnsScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;
  String _searchQuery = '';
  String? _statusFilter;
  String? _requestTypeFilter;

  static const _quickStatuses = [
    ('All', null),
    ('Requested', 'requested'),
    ('Under Review', 'under_review'),
    ('Approved', 'approved'),
    ('Refunded', 'refunded'),
    ('Completed', 'completed'),
    ('Rejected', 'rejected'),
  ];

  static const _statuses = [
    ('Requested', 'requested'),
    ('Under Review', 'under_review'),
    ('Approved', 'approved'),
    ('Rejected', 'rejected'),
    ('Pickup Arranged', 'pickup_arranged'),
    ('Collected', 'collected'),
    ('Inspected', 'inspected'),
    ('Exchange Dispatched', 'exchange_dispatched'),
    ('Replacement Dispatched', 'replacement_dispatched'),
    ('Refund Pending', 'refund_pending'),
    ('Refunded', 'refunded'),
    ('Completed', 'completed'),
    ('Cancelled', 'cancelled'),
  ];

  static const _requestTypes = [
    ('Return & Refund', 'return_refund'),
    ('Exchange', 'exchange'),
    ('Replacement', 'replacement'),
  ];

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  ReturnFilter get _filter => ReturnFilter(
    status: _statusFilter,
    requestType: _requestTypeFilter,
    search: _searchQuery.isEmpty ? null : _searchQuery,
  );

  void _onSearchChanged(String value) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _searchQuery = value.trim());
    });
  }

  void _clearSearch() {
    _debounceTimer?.cancel();
    _searchController.clear();
    setState(() => _searchQuery = '');
  }

  void _clearFilters() {
    _debounceTimer?.cancel();
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _statusFilter = null;
      _requestTypeFilter = null;
    });
  }

  Future<void> _showFilters() async {
    var status = _statusFilter;
    var requestType = _requestTypeFilter;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Container(
          padding: EdgeInsets.fromLTRB(
            20,
            18,
            20,
            MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Filter returns',
                      style: TextStyle(
                        color: kNavy,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _FilterDropdown(
                label: 'Status',
                value: status ?? '',
                options: [
                  const ('All statuses', ''),
                  ..._statuses.map((item) => (item.$1, item.$2)),
                ],
                onChanged: (value) =>
                    setSheetState(() => status = value.isEmpty ? null : value),
              ),
              const SizedBox(height: 14),
              _FilterDropdown(
                label: 'Request type',
                value: requestType ?? '',
                options: [
                  const ('All types', ''),
                  ..._requestTypes.map((item) => (item.$1, item.$2)),
                ],
                onChanged: (value) => setSheetState(
                  () => requestType = value.isEmpty ? null : value,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setSheetState(() {
                        status = null;
                        requestType = null;
                      }),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: kNavy,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(color: Colors.grey.shade300),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Reset'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _statusFilter = status;
                          _requestTypeFilter = requestType;
                        });
                        Navigator.pop(sheetContext);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryOrange,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Apply filters',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = _filter;
    final activeFilterCount =
        (_statusFilter == null ? 0 : 1) + (_requestTypeFilter == null ? 0 : 1);

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: const Text(
          'My Returns',
          style: TextStyle(
            color: kNavy,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6F7F9),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE9EBEF)),
                          ),
                          child: TextField(
                            controller: _searchController,
                            onChanged: _onSearchChanged,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: 'Search returns, orders or products',
                              hintStyle: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: 13,
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                color: kMuted,
                              ),
                              suffixIcon: _searchController.text.isEmpty
                                  ? null
                                  : IconButton(
                                      onPressed: _clearSearch,
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 13,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 48,
                        width: 48,
                        child: OutlinedButton(
                          onPressed: _showFilters,
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            foregroundColor: kNavy,
                            side: BorderSide(color: Colors.grey.shade300),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              const Icon(Icons.tune_rounded),
                              if (activeFilterCount > 0)
                                Positioned(
                                  right: -7,
                                  top: -7,
                                  child: Container(
                                    width: 17,
                                    height: 17,
                                    alignment: Alignment.center,
                                    decoration: const BoxDecoration(
                                      color: AppColors.primaryOrange,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '$activeFilterCount',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _quickStatuses.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final item = _quickStatuses[index];
                        final selected = _statusFilter == item.$2;
                        return ChoiceChip(
                          label: Text(item.$1),
                          selected: selected,
                          onSelected: (_) =>
                              setState(() => _statusFilter = item.$2),
                          showCheckmark: false,
                          selectedColor: AppColors.primaryOrange,
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: selected
                                ? AppColors.primaryOrange
                                : Colors.grey.shade300,
                          ),
                          labelStyle: TextStyle(
                            color: selected ? Colors.white : kNavy,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _ReturnsListContent(
                filter: filter,
                hasFilters: filter.hasActiveFilters,
                onClearFilters: _clearFilters,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterDropdown extends StatelessWidget {
  final String label;
  final String value;
  final List<(String, String)> options;
  final ValueChanged<String> onChanged;

  const _FilterDropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: kNavy,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 7),
        DropdownButtonFormField<String>(
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFFF7F8FA),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
          ),
          items: options
              .map(
                (item) => DropdownMenuItem(
                  value: item.$2,
                  child: Text(item.$1, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
        ),
      ],
    );
  }
}

class _ReturnsListContent extends ConsumerStatefulWidget {
  final ReturnFilter filter;
  final bool hasFilters;
  final VoidCallback onClearFilters;

  const _ReturnsListContent({
    required this.filter,
    required this.hasFilters,
    required this.onClearFilters,
  });

  @override
  ConsumerState<_ReturnsListContent> createState() =>
      _ReturnsListContentState();
}

class _ReturnsListContentState extends ConsumerState<_ReturnsListContent> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.hasClients &&
        _scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 180) {
      ref.read(returnListProvider(widget.filter).notifier).fetchNextPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(returnListProvider(widget.filter));

    return RefreshIndicator(
      color: AppColors.primaryOrange,
      onRefresh: () async {
        await Future.wait([
          ref.read(returnListProvider(widget.filter).notifier).fetchReturns(),
          ref
              .read(
                orderListProvider(const OrderFilter(status: 'delivered'))
                    .notifier,
              )
              .fetchOrders(),
        ]);
      },
      child: ListView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          EligibleReturnOrdersSection(returnFilter: widget.filter),
          if (state.isLoading && state.returns.isEmpty)
            const SizedBox(
              height: 180,
              child: Center(
                child: CircularProgressIndicator(
                  color: AppColors.primaryOrange,
                ),
              ),
            )
          else if (state.error != null && state.returns.isEmpty)
            SizedBox(
              height: 230,
              child: _MessageState(
                icon: Icons.cloud_off_outlined,
                title: 'Could not load returns',
                subtitle: state.error!,
                actionLabel: 'Try again',
                onAction: () => ref
                    .read(returnListProvider(widget.filter).notifier)
                    .fetchReturns(),
              ),
            )
          else if (state.returns.isEmpty)
            SizedBox(
              height: 230,
              child: _MessageState(
                icon: Icons.assignment_return_outlined,
                title: widget.hasFilters
                    ? 'No matching returns'
                    : 'No returns yet',
                subtitle: widget.hasFilters
                    ? 'Try adjusting your search or filters.'
                    : 'Your submitted return and exchange requests will appear here.',
                actionLabel: widget.hasFilters ? 'Clear filters' : null,
                onAction: widget.hasFilters ? widget.onClearFilters : null,
              ),
            )
          else ...[
            for (var index = 0; index < state.returns.length; index++)
              Padding(
                padding: EdgeInsets.fromLTRB(16, index == 0 ? 8 : 0, 16, 12),
                child: _ReturnCard(
                  returnRequest: state.returns[index],
                  onTap: () async {
                    final cancelled = await context.push<bool>(
                      '/account/returns/${state.returns[index].id}',
                    );
                    if (cancelled == true && context.mounted) {
                      await Future.wait([
                        ref
                            .read(returnListProvider(widget.filter).notifier)
                            .fetchReturns(),
                        ref
                            .read(
                              orderListProvider(
                                const OrderFilter(status: 'delivered'),
                              ).notifier,
                            )
                            .fetchOrders(),
                      ]);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Return request cancelled.'),
                        ),
                      );
                    }
                  },
                ),
              ),
            if (state.isFetchingMore)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primaryOrange,
                  ),
                ),
              ),
            if (state.error != null)
              TextButton.icon(
                onPressed: () => ref
                    .read(returnListProvider(widget.filter).notifier)
                    .fetchReturns(),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Could not load more. Tap to retry.'),
              ),
          ],
        ],
      ),
    );
  }
}

class _ReturnCard extends StatelessWidget {
  final ReturnRequest returnRequest;
  final VoidCallback onTap;

  const _ReturnCard({required this.returnRequest, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final statusColor = returnStatusColor(returnRequest.status);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE9EBEF)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.035),
                blurRadius: 12,
                offset: const Offset(0, 4),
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
                      'Return #${returnRequest.returnNumber}',
                      style: const TextStyle(
                        color: kNavy,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  _StatusBadge(
                    label: returnRequest.formattedStatusLabel,
                    color: statusColor,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${returnRequest.formattedRequestTypeLabel}  ·  ${_formatDate(returnRequest.createdAt)}',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ProductImage(url: returnRequest.productImage, size: 68),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          returnRequest.productName ?? 'Item',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: kNavy,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Order #${returnRequest.orderNumber}',
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Quantity: ${returnRequest.quantity}',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (returnRequest.reason.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  returnRequest.reason,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.grey.shade700,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if (returnRequest.refundAmount > 0)
                    Expanded(
                      child: Text(
                        'Refund ${formatNPR(returnRequest.refundAmount)}',
                        style: const TextStyle(
                          color: AppColors.primaryOrange,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  const Text(
                    'View details',
                    style: TextStyle(
                      color: kNavy,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: kNavy,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductImage extends StatelessWidget {
  final String? url;
  final double size;

  const _ProductImage({required this.url, required this.size});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.inventory_2_outlined,
        color: Colors.grey,
        size: 26,
      ),
    );

    if (url == null || url!.isEmpty) return placeholder;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: CachedNetworkImage(
        imageUrl: url!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorWidget: (_, _, _) => placeholder,
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _MessageState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 58, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: kNavy,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

Color returnStatusColor(String status) {
  switch (status.toLowerCase()) {
    case 'requested':
    case 'under_review':
      return const Color(0xFFB76A00);
    case 'approved':
    case 'pickup_arranged':
    case 'collected':
    case 'inspected':
      return const Color(0xFF2467B2);
    case 'exchange_dispatched':
    case 'replacement_dispatched':
    case 'refund_pending':
      return const Color(0xFF7146A5);
    case 'refunded':
    case 'completed':
      return const Color(0xFF21834A);
    case 'rejected':
    case 'cancelled':
      return const Color(0xFFB73737);
    default:
      return Colors.grey;
  }
}

String _formatDate(DateTime? date) {
  if (date == null) return 'Date unavailable';
  return DateFormat('MMM d, yyyy').format(date.toLocal());
}
