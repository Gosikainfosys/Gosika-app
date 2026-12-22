import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/payment_utils.dart';
import '../../core/theme/app_colors.dart';
import '../../models/order.dart';
import '../../providers/auth_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/review_provider.dart';
import '../../services/checkout_service.dart';
import '../message/message_screen.dart' show showChatDetailSheet;

class OrderDetailScreen extends ConsumerStatefulWidget {
  final String orderId;
  const OrderDetailScreen({super.key, required this.orderId});

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  Timer? _timer;
  int _secondsRemaining = 0;
  bool _isContactingSupport = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCountdown(int initialSeconds) {
    _timer?.cancel();
    setState(() => _secondsRemaining = initialSeconds);
    if (_secondsRemaining > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (_secondsRemaining <= 1) {
          t.cancel();
          setState(() => _secondsRemaining = 0);
        } else {
          setState(() => _secondsRemaining--);
        }
      });
    }
  }

  String _formatTimerText(int totalSecs) {
    final mins = totalSecs ~/ 60;
    final secs = totalSecs % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  Future<void> _contactSupport() async {
    setState(() => _isContactingSupport = true);
    try {
      final conversation = await ref
          .read(conversationsListProvider.notifier)
          .getOrCreateSupport();
      if (mounted) {
        showChatDetailSheet(context, conversation.id, conversation.title);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to connect to support: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isContactingSupport = false);
    }
  }

  void _showCancelBottomSheet(BuildContext context, Order order) {
    String selectedReason = order.allowedCancellationReasons.isNotEmpty
        ? order.allowedCancellationReasons.first
        : 'Mind changed';
    final explanationCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isCancelling = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final bool isOther = selectedReason == 'Other';

          return Container(
            padding: EdgeInsets.only(
              top: 20,
              left: 20,
              right: 20,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Cancel Order',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: kNavy,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Please select a reason for cancelling Order #${order.orderNumber}:',
                      style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                    ),
                    const SizedBox(height: 12),
                    ...order.allowedCancellationReasons.map((reason) {
                      return RadioListTile<String>(
                        title: Text(
                          reason,
                          style: const TextStyle(fontSize: 13, color: kNavy),
                        ),
                        value: reason,
                        groupValue: selectedReason,
                        activeColor: AppColors.primaryOrange,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        onChanged: (val) {
                          if (val != null) {
                            setSheetState(() => selectedReason = val);
                          }
                        },
                      );
                    }),
                    if (isOther) ...[
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: explanationCtrl,
                        maxLines: 3,
                        validator: (val) {
                          if (isOther && (val == null || val.trim().isEmpty)) {
                            return 'Please provide an explanation for cancellation';
                          }
                          return null;
                        },
                        decoration: InputDecoration(
                          labelText: 'Please explain reason *',
                          alignLabelWithHint: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          contentPadding: const EdgeInsets.all(12),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: isCancelling
                            ? null
                            : () async {
                                if (isOther &&
                                    !formKey.currentState!.validate()) {
                                  return;
                                }
                                setSheetState(() => isCancelling = true);
                                try {
                                  await ref
                                      .read(orderServiceProvider)
                                      .cancelOrder(
                                        order.id,
                                        reason: selectedReason,
                                        explanation: isOther
                                            ? explanationCtrl.text.trim()
                                            : null,
                                      );
                                  if (context.mounted) {
                                    Navigator.pop(context);
                                    ref.invalidate(
                                      orderDetailProvider(widget.orderId),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Order cancelled successfully.',
                                        ),
                                        backgroundColor: Colors.green,
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Cancellation failed: $e',
                                        ),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                } finally {
                                  setSheetState(() => isCancelling = false);
                                }
                              },
                        child: isCancelling
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Confirm Cancellation',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orderAsync = ref.watch(orderDetailProvider(widget.orderId));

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
        ),
        title: const Text(
          'Order Details',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: AppColors.darkText,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              tooltip: 'Contact support',
              onPressed: _isContactingSupport ? null : _contactSupport,
              style: IconButton.styleFrom(
                backgroundColor: AppColors.white,
                shape: const CircleBorder(),
                side: const BorderSide(color: AppColors.border),
              ),
              icon: _isContactingSupport
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.headset_mic_outlined, size: 20),
            ),
          ),
        ],
      ),
      body: orderAsync.when(
        data: (order) {
          if (_timer == null && order.cancellationSecondsRemaining > 0) {
            _startCountdown(order.cancellationSecondsRemaining);
          }

          final trackingAsync = ref.watch(orderTrackingProvider(order.id));
          final itemsList = _getOrderItems(order);

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildOrderOverview(order),
                const SizedBox(height: 14),
                _buildStatusTimeline(order, trackingAsync),
                const SizedBox(height: 14),

                if (order.canCancel && _secondsRemaining > 0)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.primaryOrange.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.timer_outlined,
                          color: AppColors.primaryOrange,
                          size: 24,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Cancellation Available',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: kNavy,
                                ),
                              ),
                              Text(
                                'Window expires in ${_formatTimerText(_secondsRemaining)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.primaryOrange,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () =>
                              _showCancelBottomSheet(context, order),
                          child: const Text(
                            'Cancel Order',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else if (order.cancellationBlockedReason != null &&
                    order.cancellationBlockedReason!.isNotEmpty &&
                    !order.canCancel)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: Colors.grey[700],
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            order.cancellationBlockedReason!,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[800],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                if (order.paymentMethod.toLowerCase() != 'cod' &&
                    order.paymentStatus.toLowerCase() != 'paid')
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.orange.shade300,
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.orange.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            paymentMethodIcon(order.paymentMethod),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${getPaymentMethodLabel(order.paymentMethod)} Payment ${order.paymentStatus.toUpperCase()}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: Colors.orange.shade900,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade200,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                order.paymentStatus.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange.shade900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Payment confirmation is pending from gateway. Tap below to verify status or retry payment.',
                          style: TextStyle(
                            fontSize: 12,
                            color: kNavy,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: kNavy,
                                  side: BorderSide(
                                    color: Colors.orange.shade400,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                ),
                                onPressed: () => _verifyOrderPayment(order),
                                icon: const Icon(
                                  Icons.refresh,
                                  size: 16,
                                  color: AppColors.primaryOrange,
                                ),
                                label: const Text(
                                  'Verify Status',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primaryOrange,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  elevation: 0,
                                ),
                                onPressed: () => _retryOrderPayment(order),
                                icon: const Icon(Icons.payment, size: 16),
                                label: Text(
                                  'Pay Now',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                if (order.hasDeliveryOtp &&
                    order.deliveryOtp != null &&
                    order.deliveryOtp!.isNotEmpty)
                  _buildDeliveryOtpSection(order.deliveryOtp!),
                _buildOrderItemsSection(itemsList),
                const SizedBox(height: 14),
                if (order.shippingAddress != null) ...[
                  _buildShippingAddressSection(order.shippingAddress!),
                  const SizedBox(height: 14),
                ],
                _buildPaymentInfoSection(order),
                const SizedBox(height: 14),
                _buildPriceSummarySection(order),
                if (order.canRequestReturn)
                  _buildReturnWindowSection(
                    context,
                    order.returnWindowExpiresAt,
                  ),
                const SizedBox(height: 12),
              ],
            ),
          );
        },
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primaryOrange),
        ),
        error: (err, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Could not load order details.',
                style: TextStyle(color: AppColors.darkText),
              ),
              const SizedBox(height: 12),
              Text(
                err.toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.secondaryText),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () =>
                    ref.invalidate(orderDetailProvider(widget.orderId)),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: orderAsync.when(
        data: (order) => _buildBottomActions(order),
        loading: () => null,
        error: (error, stackTrace) => null,
      ),
    );
  }

  List<OrderItem> _getOrderItems(Order order) {
    if (order.items.isNotEmpty) return order.items;
    return order.vendorOrders
        .expand((vendorOrder) => vendorOrder.items)
        .toList();
  }

  Widget _buildOrderOverview(Order order) {
    final statusColor = _getStatusColor(order.status);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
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
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _statusBadge(_formatStatus(order.status), statusColor),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Placed on ${_formatDateTime(order.placedAt)}',
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontSize: 12,
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: AppColors.lightPeach),
          ),
          Row(
            children: [
              const Icon(
                Icons.local_shipping_outlined,
                color: AppColors.primaryOrange,
                size: 19,
              ),
              const SizedBox(width: 8),
              const Text(
                'Estimated Delivery',
                style: TextStyle(color: AppColors.secondaryText, fontSize: 12),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  _estimatedDeliveryText(),
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _estimatedDeliveryText() {
    return '$kEstimatedDeliveryMinDays-$kEstimatedDeliveryMaxDays days after order date';
  }

  Widget _buildStatusTimeline(
    Order order,
    AsyncValue<List<OrderTracking>> trackingAsync,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Order Status',
            style: TextStyle(
              color: AppColors.darkText,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          trackingAsync.when(
            data: (events) => events.isEmpty
                ? _buildCurrentStatus(order)
                : _buildTrackingEvents(events),
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primaryOrange,
                  ),
                ),
              ),
            ),
            error: (error, stackTrace) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCurrentStatus(order),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Detailed tracking updates are unavailable.',
                        style: TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          ref.invalidate(orderTrackingProvider(order.id)),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackingEvents(List<OrderTracking> events) {
    final chronologicalEvents = [...events]
      ..sort((first, second) {
        final firstTime = first.trackedAt;
        final secondTime = second.trackedAt;
        if (firstTime == null) return secondTime == null ? 0 : -1;
        if (secondTime == null) return 1;
        return firstTime.compareTo(secondTime);
      });

    return Column(
      children: List.generate(chronologicalEvents.length, (index) {
        final event = chronologicalEvents[index];
        final isLast = index == chronologicalEvents.length - 1;
        final statusColor = _getStatusColor(event.status);
        final label = event.title?.trim().isNotEmpty == true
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
                      shape: BoxShape.circle,
                      color: isLast ? AppColors.paleOrange : statusColor,
                      border: Border.all(
                        color: isLast ? AppColors.primaryOrange : statusColor,
                        width: isLast ? 2 : 1,
                      ),
                    ),
                    child: Icon(
                      isLast ? Icons.circle : Icons.check,
                      size: isLast ? 8 : 12,
                      color: isLast ? AppColors.primaryOrange : Colors.white,
                    ),
                  ),
                  if (!isLast)
                    Container(
                      width: 2,
                      height: 38,
                      color: AppColors.primaryOrange.withValues(alpha: 0.55),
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
                            label,
                            style: const TextStyle(
                              color: AppColors.darkText,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (event.trackedAt != null)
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
                            size: 13,
                            color: AppColors.primaryOrange,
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

  Widget _buildCurrentStatus(Order order) {
    final statusColor = _getStatusColor(order.status);
    final isCancelled = {
      'cancelled',
      'rejected',
      'failed',
    }.contains(order.status.toLowerCase());

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: statusColor.withValues(alpha: 0.12),
            border: Border.all(color: statusColor, width: 2),
          ),
          child: Icon(
            isCancelled ? Icons.close : Icons.circle,
            size: isCancelled ? 12 : 7,
            color: statusColor,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _formatStatus(order.status),
                style: TextStyle(
                  color: statusColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                isCancelled && order.cancelledReason != null
                    ? order.cancelledReason!
                    : 'Detailed updates will appear here as your order progresses.',
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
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
          fontSize: 11,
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

  Widget _buildBottomActions(Order order) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        decoration: BoxDecoration(
          color: AppColors.white,
          border: Border(top: BorderSide(color: AppColors.border)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x08000000),
              blurRadius: 10,
              offset: Offset(0, -3),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _showOrderReceipt(order),
                icon: const Icon(Icons.receipt_long_outlined, size: 18),
                label: const Text('View Receipt'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.darkText,
                  side: const BorderSide(color: AppColors.border),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () => context.push('/orders/${order.id}/tracking'),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: const Text('Track Order'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryOrange,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showOrderReceipt(Order order) {
    final items = _getOrderItems(order);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Order Receipt',
                      style: TextStyle(
                        color: AppColors.darkText,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Text(
                'Order #${order.orderNumber}  •  ${_formatDateTime(order.placedAt)}',
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 12,
                ),
              ),
              const Divider(height: 24),
              ...items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${item.productName} × ${item.quantity}',
                          style: const TextStyle(
                            color: AppColors.darkText,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Text(
                        formatNPR(
                          item.lineTotal > 0
                              ? item.lineTotal
                              : item.unitPrice * item.quantity,
                        ),
                        style: const TextStyle(
                          color: AppColors.darkText,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 12),
              _buildPriceRow('Subtotal', formatNPR(order.subtotal)),
              if (order.discount > 0)
                _buildPriceRow(
                  'Discount',
                  '- ${formatNPR(order.discount)}',
                  isDiscount: true,
                ),
              _buildPriceRow(
                'Delivery Charge',
                order.deliveryCharge <= 0
                    ? 'Free'
                    : formatNPR(order.deliveryCharge),
              ),
              if (order.tax > 0) _buildPriceRow('Tax', formatNPR(order.tax)),
              const Divider(height: 20),
              _buildPriceRow(
                'Total Amount',
                formatNPR(order.grandTotal),
                isBold: true,
              ),
            ],
          ),
        ),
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

  // Section C: Delivery OTP Box
  Widget _buildDeliveryOtpSection(String otp) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.blue.shade200, width: 1.5),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.verified_user_rounded,
                color: Colors.blue.shade700,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Share this OTP with your delivery person',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Colors.blue.shade900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade300),
            ),
            child: Text(
              otp,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                letterSpacing: 6,
                color: Colors.blue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Section D: Order Items
  Widget _buildOrderItemsSection(List<OrderItem> items) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Items (${items.length})',
            style: const TextStyle(
              color: AppColors.darkText,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (items.isEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'No item details are available for this order.',
              style: TextStyle(color: AppColors.secondaryText, fontSize: 12),
            ),
          ],
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0) const Divider(height: 20),
            _buildOrderItem(items[index]),
          ],
        ],
      ),
    );
  }

  Widget _buildOrderItem(OrderItem item) {
    final itemTotal = item.lineTotal > 0
        ? item.lineTotal
        : item.unitPrice * item.quantity;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 68,
            height: 68,
            color: AppColors.creamBackground,
            child: item.image == null || item.image!.isEmpty
                ? const Icon(
                    Icons.shopping_bag_outlined,
                    color: AppColors.secondaryText,
                    size: 28,
                  )
                : CachedNetworkImage(
                    imageUrl: item.image!,
                    fit: BoxFit.cover,
                    errorWidget: (context, url, error) => const Icon(
                      Icons.shopping_bag_outlined,
                      color: AppColors.secondaryText,
                      size: 28,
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
                item.productName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.darkText,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Qty: ${item.quantity}${item.variantName == null || item.variantName!.isEmpty ? '' : ' · ${item.variantName}'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                formatNPR(item.unitPrice),
                style: const TextStyle(
                  color: AppColors.darkText,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (item.canRequestReturn)
                TextButton(
                  onPressed: () => context.push('/account/returns'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primaryOrange,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    alignment: Alignment.centerLeft,
                  ),
                  child: const Text('Request Return'),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          formatNPR(itemTotal),
          style: const TextStyle(
            color: AppColors.darkText,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // Section E: Price Summary
  Widget _buildPriceSummarySection(Order order) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Price Details',
          style: TextStyle(
            color: AppColors.darkText,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _cardDecoration(),
          child: Column(
            children: [
              _buildPriceRow('Subtotal', formatNPR(order.subtotal)),
              _buildPriceRow(
                'Delivery Fee',
                order.deliveryCharge <= 0
                    ? 'Free'
                    : formatNPR(order.deliveryCharge),
              ),
              if (order.discount > 0)
                _buildPriceRow(
                  'Discount',
                  '- ${formatNPR(order.discount)}',
                  isDiscount: true,
                ),
              if (order.tax > 0) _buildPriceRow('Tax', formatNPR(order.tax)),
              const Divider(height: 20),
              _buildPriceRow(
                'Total Amount',
                formatNPR(order.grandTotal),
                isBold: true,
              ),
              if (order.refundedAmount > 0) ...[
                const SizedBox(height: 4),
                _buildPriceRow(
                  'Refunded Amount',
                  '- ${formatNPR(order.refundedAmount)}',
                  isRefund: true,
                ),
                _buildPriceRow(
                  'Net Total',
                  formatNPR(order.netTotal),
                  isBold: true,
                  isHighlight: true,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPriceRow(
    String label,
    String value, {
    bool isBold = false,
    bool isDiscount = false,
    bool isRefund = false,
    bool isHighlight = false,
  }) {
    Color valueColor = AppColors.darkText;
    if (isDiscount) valueColor = Colors.green;
    if (isRefund) valueColor = Colors.red;
    if (isHighlight) valueColor = AppColors.primaryOrange;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isBold ? 14 : 13,
              color: isBold ? AppColors.darkText : AppColors.secondaryText,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 15 : 13,
              color: valueColor,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // Section F: Shipping Address
  Widget _buildShippingAddressSection(Map<String, dynamic> addr) {
    final fullName =
        addr['full_name']?.toString() ?? addr['name']?.toString() ?? '';
    final phone = addr['phone']?.toString() ?? '';
    final line1 =
        addr['address_line_1']?.toString() ?? addr['address']?.toString() ?? '';
    final line2 = addr['address_line_2']?.toString();
    final district = addr['district']?.toString();
    final province = addr['province']?.toString();

    final addressLines = [
      line1,
      if (line2 != null && line2.isNotEmpty) line2,
      district,
      province,
    ].whereType<String>().where((line) => line.trim().isNotEmpty).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Delivery Address',
            style: TextStyle(
              color: AppColors.darkText,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.location_on_outlined,
                color: AppColors.primaryOrange,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (fullName.isNotEmpty)
                      Text(
                        fullName,
                        style: const TextStyle(
                          color: AppColors.darkText,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (phone.isNotEmpty)
                      Text(
                        phone,
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 12,
                        ),
                      ),
                    if (addressLines.isNotEmpty)
                      Text(
                        addressLines.join(', '),
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _verifyOrderPayment(Order order) async {
    try {
      final apiClient = ref.read(apiClientProvider);
      final checkoutService = CheckoutService(apiClient);
      if (order.paymentMethod.toLowerCase() == 'esewa') {
        await checkoutService.verifyEsewaByOrder(order.id);
      }
      ref.invalidate(orderDetailProvider(order.id));
      ref.invalidate(productDetailProvider);
      ref.invalidate(allProductsProvider);
      ref.invalidate(featuredProductsProvider);
      ref.invalidate(productListProvider);
      ref.invalidate(orderListProvider);
      ref.invalidate(pendingReviewsProvider);
      ref.invalidate(customerReviewsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment status checked with backend.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Verification failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _retryOrderPayment(Order order) async {
    try {
      final apiClient = ref.read(apiClientProvider);
      final checkoutService = CheckoutService(apiClient);
      final paymentData = await checkoutService.initiatePayment(
        orderId: order.id,
        method: order.paymentMethod,
      );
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
              'method': order.paymentMethod,
              'paymentUrl': paymentUrl,
              'paymentForm': paymentForm,
            },
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to initiate payment: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Section G: Payment Info
  Widget _buildPaymentInfoSection(Order order) {
    final method = order.paymentMethod;
    final status = order.paymentStatus;
    final statusColor = getPaymentStatusColor(status);
    final paymentLabel = getPaymentMethodLabel(method);
    final statusLabel =
        status.toLowerCase() == 'paid' && method.toLowerCase() != 'cod'
        ? 'Paid via $paymentLabel'
        : status.replaceAll('_', ' ').toUpperCase();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Payment Method',
            style: TextStyle(
              color: AppColors.darkText,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              method.toLowerCase() == 'cod'
                  ? const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: AppColors.successGreen,
                      size: 22,
                    )
                  : paymentMethodIcon(method),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      paymentLabel,
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (method.toLowerCase() != 'cod')
                      const Text(
                        'or Cash on Delivery',
                        style: TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    statusLabel,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Section H: Return Window
  Widget _buildReturnWindowSection(
    BuildContext context,
    DateTime? returnWindowExpiresAt,
  ) {
    final dateStr = returnWindowExpiresAt != null
        ? DateFormat('MMM d, yyyy').format(returnWindowExpiresAt)
        : '';

    return Container(
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.teal.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.teal.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.assignment_return_rounded,
                color: Colors.teal.shade700,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Return Available',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.teal.shade900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (dateStr.isNotEmpty)
            Text(
              'Return window closes on $dateStr',
              style: TextStyle(fontSize: 12, color: Colors.teal.shade800),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => context.push('/account/returns'),
              icon: const Icon(
                Icons.assignment_return_outlined,
                color: Colors.white,
                size: 18,
              ),
              label: const Text(
                'Request Return',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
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

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return 'N/A';
    return DateFormat('MMM d, yyyy • h:mm a').format(dt);
  }
}
