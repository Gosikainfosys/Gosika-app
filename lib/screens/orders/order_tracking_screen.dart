import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../models/order.dart';
import '../../providers/order_provider.dart';

class OrderTrackingScreen extends ConsumerWidget {
  final String orderId;

  const OrderTrackingScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orderAsync = ref.watch(orderDetailProvider(orderId));
    final trackingAsync = ref.watch(orderTrackingProvider(orderId));

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: AppColors.creamBackground,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/orders');
            }
          },
          style: IconButton.styleFrom(
            backgroundColor: AppColors.white,
            shape: const CircleBorder(),
            side: const BorderSide(color: AppColors.border),
          ),
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
        ),
        title: const Text(
          'Track Order',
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
              tooltip: 'Contact support',
              onPressed: () => context.push('/messages'),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.white,
                shape: const CircleBorder(),
                side: const BorderSide(color: AppColors.border),
              ),
              icon: const Icon(Icons.headset_mic_outlined, size: 20),
            ),
          ),
        ],
      ),
      body: orderAsync.when(
        data: (order) {
          final events = trackingAsync.valueOrNull ?? const <OrderTracking>[];
          final partner = _deliveryPartner(order);
          final items = _orderItems(order);

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildStatusSummary(order, trackingAsync, events),
                const SizedBox(height: 14),
                _buildOrderCard(context, order, items),
                if (partner != null) ...[
                  const SizedBox(height: 14),
                  _buildDeliveryPartnerCard(context, partner),
                ],
                if (order.shippingAddress != null) ...[
                  const SizedBox(height: 14),
                  _buildAddressCard(order.shippingAddress!),
                ],
                const SizedBox(height: 14),
                _buildTimelineCard(ref, trackingAsync),
              ],
            ),
          );
        },
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primaryOrange),
        ),
        error: (error, stackTrace) => _buildOrderError(context, ref, error),
      ),
      bottomNavigationBar: orderAsync.when(
        data: (order) => SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            decoration: BoxDecoration(
              color: AppColors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => context.push('/orders/${order.id}'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryOrange,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('View Order Details'),
              ),
            ),
          ),
        ),
        loading: () => null,
        error: (error, stackTrace) => null,
      ),
    );
  }

  Widget _buildStatusSummary(
    Order order,
    AsyncValue<List<OrderTracking>> trackingAsync,
    List<OrderTracking> events,
  ) {
    final latestEvent = _latestEvent(events);
    final statusColor = _statusColor(order.status);
    final eventTitle = latestEvent?.title?.trim().isNotEmpty == true
        ? latestEvent!.title!
        : latestEvent == null
        ? _formatStatus(order.status)
        : _formatStatus(latestEvent.status);
    final eventDescription = latestEvent?.description?.trim().isNotEmpty == true
        ? latestEvent!.description!
        : latestEvent?.note ?? '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.schedule_rounded,
                color: AppColors.primaryOrange,
                size: 21,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eventTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (eventDescription.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        eventDescription,
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 11,
                        ),
                      ),
                    ],
                    if (latestEvent?.trackedAt != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Updated ${DateFormat('MMM d, yyyy • h:mm a').format(latestEvent!.trackedAt!)}',
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _statusBadge(_formatStatus(order.status), statusColor),
            ],
          ),
          const SizedBox(height: 18),
          _buildStatusPoints(order, trackingAsync, events),
        ],
      ),
    );
  }

  Widget _buildStatusPoints(
    Order order,
    AsyncValue<List<OrderTracking>> trackingAsync,
    List<OrderTracking> events,
  ) {
    if (events.isNotEmpty) return _buildEventStatusPoints(events);

    return trackingAsync.when(
      data: (_) => _buildSingleStatusPoint(_formatStatus(order.status)),
      loading: () => _buildSingleStatusPoint(_formatStatus(order.status)),
      error: (error, stackTrace) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSingleStatusPoint(_formatStatus(order.status)),
          const SizedBox(height: 6),
          const Text(
            'Tracking updates are unavailable.',
            style: TextStyle(color: AppColors.secondaryText, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _buildEventStatusPoints(List<OrderTracking> events) {
    final chronologicalEvents = _chronologicalEvents(events);

    return SizedBox(
      height: 58,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(chronologicalEvents.length, (index) {
            final event = chronologicalEvents[index];
            final isLatest = index == chronologicalEvents.length - 1;
            final label = event.title?.trim().isNotEmpty == true
                ? event.title!
                : _formatStatus(event.status);

            return SizedBox(
              width: 96,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 3,
                          color: index == 0
                              ? Colors.transparent
                              : AppColors.primaryOrange,
                        ),
                      ),
                      Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: isLatest
                              ? AppColors.paleOrange
                              : AppColors.primaryOrange,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.primaryOrange,
                            width: isLatest ? 2 : 1,
                          ),
                        ),
                        child: Icon(
                          isLatest ? Icons.circle : Icons.check_rounded,
                          color: isLatest
                              ? AppColors.primaryOrange
                              : Colors.white,
                          size: isLatest ? 7 : 12,
                        ),
                      ),
                      Expanded(
                        child: Container(
                          height: 3,
                          color: isLatest
                              ? Colors.transparent
                              : AppColors.primaryOrange,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isLatest
                          ? AppColors.darkText
                          : AppColors.secondaryText,
                      fontSize: 9,
                      fontWeight: isLatest
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildSingleStatusPoint(String status) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: AppColors.paleOrange,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.primaryOrange, width: 2),
          ),
          child: const Icon(
            Icons.circle,
            color: AppColors.primaryOrange,
            size: 7,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            status,
            style: const TextStyle(
              color: AppColors.darkText,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOrderCard(
    BuildContext context,
    Order order,
    List<OrderItem> items,
  ) {
    final firstItem = items.isEmpty ? null : items.first;
    final itemPrice = firstItem == null
        ? 0.0
        : firstItem.lineTotal > 0
        ? firstItem.lineTotal
        : firstItem.unitPrice * firstItem.quantity;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 66,
                  height: 66,
                  color: AppColors.creamBackground,
                  child:
                      firstItem == null ||
                          firstItem.image == null ||
                          firstItem.image!.isEmpty
                      ? const Icon(
                          Icons.shopping_bag_outlined,
                          color: AppColors.secondaryText,
                        )
                      : CachedNetworkImage(
                          imageUrl: firstItem.image!,
                          fit: BoxFit.cover,
                          errorWidget: (context, url, error) => const Icon(
                            Icons.shopping_bag_outlined,
                            color: AppColors.secondaryText,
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
                      'Order #${order.orderNumber}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (firstItem != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        firstItem.productName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.darkText,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Qty: ${firstItem.quantity} · ${formatNPR(itemPrice)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 11,
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 4),
                      const Text(
                        'Order item details are unavailable.',
                        style: TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (items.length > 1) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '+${items.length - 1} more item${items.length == 2 ? '' : 's'}',
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 11,
                ),
              ),
            ),
          ],
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => context.push('/orders/${order.id}'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryOrange,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 30),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('View Order Details  →'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeliveryPartnerCard(
    BuildContext context,
    DeliveryPartnerSummary partner,
  ) {
    final vehicle = [
      partner.vehicleType,
      partner.vehicleNumber,
    ].whereType<String>().where((value) => value.trim().isNotEmpty).join(' · ');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.paleOrange,
            child: Icon(
              Icons.delivery_dining_rounded,
              color: AppColors.primaryOrange,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  partner.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  vehicle.isEmpty ? 'Delivery partner' : vehicle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Message support',
            onPressed: () => context.push('/messages'),
            icon: const Icon(
              Icons.chat_bubble_outline_rounded,
              color: AppColors.darkText,
            ),
          ),
          if (partner.phone != null && partner.phone!.trim().isNotEmpty)
            IconButton(
              tooltip: 'Call delivery partner',
              onPressed: () => _callDeliveryPartner(context, partner.phone!),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.primaryOrange,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.call_rounded),
            ),
        ],
      ),
    );
  }

  Future<void> _callDeliveryPartner(BuildContext context, String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    try {
      final launched = await launchUrl(uri);
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not start a phone call.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start a phone call: $error')),
        );
      }
    }
  }

  Widget _buildAddressCard(Map<String, dynamic> address) {
    final name =
        address['name']?.toString() ?? address['full_name']?.toString() ?? '';
    final street =
        address['street']?.toString() ??
        address['address_line_1']?.toString() ??
        address['address']?.toString() ??
        '';
    final city =
        address['municipality']?.toString() ??
        address['city']?.toString() ??
        '';
    final district = address['district']?.toString() ?? '';
    final province = address['province']?.toString() ?? '';
    final locality = [
      street,
      city,
      district,
    ].where((part) => part.trim().isNotEmpty).toList();
    final addressText = [
      if (locality.isNotEmpty) locality.join(', '),
      if (province.isNotEmpty) province,
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          const Icon(
            Icons.location_on_outlined,
            color: AppColors.primaryOrange,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Delivery Address',
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (name.isNotEmpty)
                  Text(
                    name,
                    style: const TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 11,
                    ),
                  ),
                if (addressText.isNotEmpty)
                  Text(
                    addressText,
                    style: const TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineCard(
    WidgetRef ref,
    AsyncValue<List<OrderTracking>> trackingAsync,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Live Tracking Status',
            style: TextStyle(
              color: AppColors.darkText,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          trackingAsync.when(
            data: (events) =>
                events.isEmpty ? _buildEmptyState() : _buildTimeline(events),
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(
                  color: AppColors.primaryOrange,
                ),
              ),
            ),
            error: (error, stackTrace) => Center(
              child: Column(
                children: [
                  const Text(
                    'Tracking updates are temporarily unavailable.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 12,
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(orderTrackingProvider(orderId)),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeline(List<OrderTracking> events) {
    final chronologicalEvents = _chronologicalEvents(events);

    return Column(
      children: List.generate(chronologicalEvents.length, (index) {
        final event = chronologicalEvents[index];
        final isLatest = index == chronologicalEvents.length - 1;
        final title = event.title?.trim().isNotEmpty == true
            ? event.title!
            : _formatStatus(event.status);
        final description = event.description?.trim().isNotEmpty == true
            ? event.description!
            : event.note;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 18,
              child: Column(
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: isLatest
                          ? AppColors.paleOrange
                          : AppColors.primaryOrange,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primaryOrange,
                        width: isLatest ? 2 : 1,
                      ),
                    ),
                    child: Icon(
                      isLatest ? Icons.circle : Icons.check_rounded,
                      color: isLatest ? AppColors.primaryOrange : Colors.white,
                      size: isLatest ? 7 : 12,
                    ),
                  ),
                  if (!isLatest)
                    Container(
                      height: 40,
                      width: 2,
                      color: AppColors.primaryOrange.withValues(alpha: 0.5),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              color: isLatest
                                  ? AppColors.darkText
                                  : AppColors.darkText,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (event.trackedAt != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            DateFormat('MMM d, yyyy • h:mm a')
                                .format(event.trackedAt!),
                            textAlign: TextAlign.end,
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        description,
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    if (event.locationZone?.trim().isNotEmpty == true) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            color: AppColors.primaryOrange,
                            size: 13,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              event.locationZone!,
                              style: const TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildEmptyState() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 18),
      child: Column(
        children: [
          Icon(Icons.route_outlined, color: AppColors.secondaryText, size: 36),
          SizedBox(height: 8),
          Text(
            'No delivery updates yet',
            style: TextStyle(
              color: AppColors.darkText,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Updates appear here when the delivery partner records them.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.secondaryText, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderError(BuildContext context, WidgetRef ref, Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Could not load this order.',
              style: TextStyle(
                color: AppColors.darkText,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.secondaryText,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => ref.invalidate(orderDetailProvider(orderId)),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  DeliveryPartnerSummary? _deliveryPartner(Order order) {
    for (final vendorOrder in order.vendorOrders) {
      final partner = vendorOrder.deliveryPartner;
      if (partner != null && partner.name.trim().isNotEmpty) return partner;
    }
    return null;
  }

  List<OrderItem> _orderItems(Order order) {
    if (order.items.isNotEmpty) return order.items;
    return order.vendorOrders
        .expand((vendorOrder) => vendorOrder.items)
        .toList();
  }

  OrderTracking? _latestEvent(List<OrderTracking> events) {
    if (events.isEmpty) return null;
    return _chronologicalEvents(events).last;
  }

  List<OrderTracking> _chronologicalEvents(List<OrderTracking> events) {
    return [...events]..sort((first, second) {
      final firstTime = first.trackedAt;
      final secondTime = second.trackedAt;
      if (firstTime == null) return secondTime == null ? 0 : -1;
      if (secondTime == null) return 1;
      return firstTime.compareTo(secondTime);
    });
  }

  Widget _statusBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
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

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.lightPeach),
      boxShadow: const [
        BoxShadow(
          color: Color(0x08000000),
          blurRadius: 10,
          offset: Offset(0, 3),
        ),
      ],
    );
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'out_for_delivery':
        return Colors.amber.shade800;
      case 'delivered':
      case 'completed':
        return AppColors.successGreen;
      case 'cancelled':
      case 'failed':
      case 'rejected':
        return AppColors.errorRed;
      case 'pending':
        return Colors.orange;
      default:
        return AppColors.primaryOrange;
    }
  }

  String _formatStatus(String status) {
    if (status.isEmpty) return 'Tracking update';
    switch (status.toLowerCase()) {
      case 'out_for_delivery':
        return 'In Transit';
      case 'picked_up':
        return 'Shipped';
      case 'returned_to_vendor':
        return 'Returned to Seller';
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
}
