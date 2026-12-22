import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../models/return_model.dart';
import '../../providers/return_provider.dart';

class ReturnDetailScreen extends ConsumerStatefulWidget {
  final String returnId;

  const ReturnDetailScreen({super.key, required this.returnId});

  @override
  ConsumerState<ReturnDetailScreen> createState() => _ReturnDetailScreenState();
}

class _ReturnDetailScreenState extends ConsumerState<ReturnDetailScreen> {
  bool _isCancelling = false;

  Future<void> _cancelReturn() async {
    final shouldCancel = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel return request?'),
        content: const Text(
          'This will cancel your return request. You can submit a new request later if it is still eligible.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep request'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB73737),
            ),
            child: const Text('Cancel request'),
          ),
        ],
      ),
    );

    if (shouldCancel != true || !mounted) return;

    setState(() => _isCancelling = true);
    try {
      await ref.read(returnServiceProvider).cancelReturn(widget.returnId);
      if (mounted) context.pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isCancelling = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not cancel return: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final returnAsync = ref.watch(returnDetailProvider(widget.returnId));

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Return details',
          style: TextStyle(
            color: kNavy,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: returnAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primaryOrange),
          ),
          error: (error, _) => _DetailError(
            message: error.toString(),
            onRetry: () =>
                ref.invalidate(returnDetailProvider(widget.returnId)),
          ),
          data: (request) => _buildDetails(context, request),
        ),
      ),
    );
  }

  Widget _buildDetails(BuildContext context, ReturnRequest request) {
    final canCancel =
        request.status == 'requested' || request.status == 'under_review';

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primaryOrange,
            onRefresh: () async =>
                ref.invalidate(returnDetailProvider(widget.returnId)),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              children: [
                _OverviewCard(request: request),
                const SizedBox(height: 12),
                _ProductCard(request: request),
                const SizedBox(height: 12),
                _RequestCard(request: request),
                if (_hasLogistics(request)) ...[
                  const SizedBox(height: 12),
                  _LogisticsCard(request: request),
                ],
                if (_hasResolutionUpdates(request)) ...[
                  const SizedBox(height: 12),
                  _ResolutionCard(request: request),
                ],
                if (_hasInspection(request)) ...[
                  const SizedBox(height: 12),
                  _InspectionCard(request: request),
                ],
                if (request.media.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _MediaCard(media: request.media),
                ],
                const SizedBox(height: 12),
                _TimelineCard(events: request.statusHistory),
              ],
            ),
          ),
        ),
        if (canCancel)
          SafeArea(
            top: false,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: OutlinedButton.icon(
                onPressed: _isCancelling ? null : _cancelReturn,
                icon: _isCancelling
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.cancel_outlined),
                label: Text(
                  _isCancelling ? 'Cancelling...' : 'Cancel return request',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFB73737),
                  side: const BorderSide(color: Color(0xFFB73737)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _OverviewCard extends StatelessWidget {
  final ReturnRequest request;

  const _OverviewCard({required this.request});

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(request.status);

    return _DetailCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Return #${request.returnNumber}',
                  style: const TextStyle(
                    color: kNavy,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _StatusBadge(label: request.formattedStatusLabel, color: color),
            ],
          ),
          const SizedBox(height: 13),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: color, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.formattedStatusLabel,
                        style: TextStyle(
                          color: color,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        request.response?.isNotEmpty == true
                            ? request.response!
                            : 'Your request status is provided by the store.',
                        style: TextStyle(
                          color: kNavy.withValues(alpha: 0.75),
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: _MiniInfo(
                  label: 'Request type',
                  value: request.formattedRequestTypeLabel,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MiniInfo(
                  label: 'Submitted',
                  value: _formatDate(request.createdAt),
                ),
              ),
            ],
          ),
          if (request.windowExpiresAt != null) ...[
            const SizedBox(height: 13),
            _InfoRow(
              label: 'Return window expires',
              value: _formatDate(request.windowExpiresAt),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  final ReturnRequest request;

  const _ProductCard({required this.request});

  @override
  Widget build(BuildContext context) {
    return _DetailCard(
      title: 'Item in this request',
      icon: Icons.inventory_2_outlined,
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ProductImage(url: request.productImage),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.productName ?? 'Item',
                      style: const TextStyle(
                        color: kNavy,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'Order #${request.orderNumber}',
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Quantity: ${request.quantity}',
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (request.refundAmount > 0) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1),
            ),
            _InfoRow(
              label: 'Refund amount',
              value: formatNPR(request.refundAmount),
              valueColor: AppColors.primaryOrange,
            ),
          ],
        ],
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  final ReturnRequest request;

  const _RequestCard({required this.request});

  @override
  Widget build(BuildContext context) {
    return _DetailCard(
      title: 'Request information',
      icon: Icons.receipt_long_outlined,
      child: Column(
        children: [
          _InfoRow(
            label: 'Reason category',
            value: _humanize(request.reasonType),
          ),
          const SizedBox(height: 12),
          _InfoRow(
            label: 'Preferred resolution',
            value: _humanize(request.preferredResolution),
          ),
          const SizedBox(height: 12),
          _InfoRow(
            label: 'Reason provided',
            value: request.reason.isEmpty ? 'Not provided' : request.reason,
            multiline: true,
          ),
          if (request.reviewedAt != null) ...[
            const SizedBox(height: 12),
            _InfoRow(label: 'Reviewed', value: _formatDate(request.reviewedAt)),
          ],
        ],
      ),
    );
  }
}

class _LogisticsCard extends StatelessWidget {
  final ReturnRequest request;

  const _LogisticsCard({required this.request});

  @override
  Widget build(BuildContext context) {
    return _DetailCard(
      title: 'Return logistics',
      icon: Icons.local_shipping_outlined,
      child: Column(
        children: [
          if (_notEmpty(request.returnMethod))
            _InfoRow(
              label: 'Return method',
              value: _humanize(request.returnMethod),
            ),
          if (_notEmpty(request.returnMethod) &&
              _notEmpty(request.pickupInstructions))
            const SizedBox(height: 12),
          if (_notEmpty(request.pickupInstructions))
            _InfoRow(
              label: 'Instructions',
              value: request.pickupInstructions!,
              multiline: true,
            ),
        ],
      ),
    );
  }
}

class _InspectionCard extends StatelessWidget {
  final ReturnRequest request;

  const _InspectionCard({required this.request});

  @override
  Widget build(BuildContext context) {
    return _DetailCard(
      title: 'Item inspection',
      icon: Icons.fact_check_outlined,
      child: Column(
        children: [
          if (_notEmpty(request.inspectionConditionLabel))
            _InfoRow(
              label: 'Condition',
              value: request.inspectionConditionLabel!,
            ),
          if (_notEmpty(request.inspectionConditionLabel) &&
              _notEmpty(request.inspectionNotes))
            const SizedBox(height: 12),
          if (_notEmpty(request.inspectionNotes))
            _InfoRow(
              label: 'Inspection notes',
              value: request.inspectionNotes!,
              multiline: true,
            ),
          if (request.inspectedAt != null) ...[
            const SizedBox(height: 12),
            _InfoRow(
              label: 'Inspected on',
              value: _formatDate(request.inspectedAt),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResolutionCard extends StatelessWidget {
  final ReturnRequest request;

  const _ResolutionCard({required this.request});

  @override
  Widget build(BuildContext context) {
    return _DetailCard(
      title: 'Resolution updates',
      icon: Icons.task_alt_rounded,
      child: Column(
        children: [
          if (request.exchangeDispatchedAt != null)
            _InfoRow(
              label: 'Exchange dispatched',
              value: _formatDate(request.exchangeDispatchedAt),
            ),
          if (request.replacementDispatchedAt != null) ...[
            if (request.exchangeDispatchedAt != null)
              const SizedBox(height: 12),
            _InfoRow(
              label: 'Replacement dispatched',
              value: _formatDate(request.replacementDispatchedAt),
            ),
          ],
          if (request.closedAt != null) ...[
            if (request.exchangeDispatchedAt != null ||
                request.replacementDispatchedAt != null)
              const SizedBox(height: 12),
            _InfoRow(label: 'Closed', value: _formatDate(request.closedAt)),
          ],
        ],
      ),
    );
  }
}

class _MediaCard extends StatelessWidget {
  final List<ReturnMedia> media;

  const _MediaCard({required this.media});

  @override
  Widget build(BuildContext context) {
    return _DetailCard(
      title: 'Attached photos and videos',
      icon: Icons.attach_file_rounded,
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: media.map((item) => _MediaTile(media: item)).toList(),
      ),
    );
  }
}

class _MediaTile extends StatelessWidget {
  final ReturnMedia media;

  const _MediaTile({required this.media});

  @override
  Widget build(BuildContext context) {
    final isVideo =
        media.type.toLowerCase() == 'video' ||
        media.mimeType?.startsWith('video/') == true;
    return GestureDetector(
      onTap: !isVideo && media.url != null
          ? () => showDialog<void>(
              context: context,
              builder: (context) => Dialog(
                child: InteractiveViewer(
                  child: CachedNetworkImage(imageUrl: media.url!),
                ),
              ),
            )
          : null,
      child: SizedBox(
        width: 84,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 84,
                height: 84,
                child: media.url != null && !isVideo
                    ? CachedNetworkImage(
                        imageUrl: media.url!,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => _mediaPlaceholder(isVideo),
                      )
                    : _mediaPlaceholder(isVideo),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              media.originalName ?? (isVideo ? 'Video' : 'Photo'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mediaPlaceholder(bool isVideo) {
    return Container(
      color: const Color(0xFFF2F3F5),
      child: Icon(
        isVideo ? Icons.play_circle_outline_rounded : Icons.image_outlined,
        color: Colors.grey.shade600,
        size: 30,
      ),
    );
  }
}

class _TimelineCard extends StatelessWidget {
  final List<ReturnStatusEvent> events;

  const _TimelineCard({required this.events});

  @override
  Widget build(BuildContext context) {
    return _DetailCard(
      title: 'Status history',
      icon: Icons.timeline_rounded,
      child: events.isEmpty
          ? Text(
              'No status history is available for this request yet.',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 13,
                height: 1.4,
              ),
            )
          : Column(
              children: [
                for (var index = 0; index < events.length; index++)
                  _TimelineEvent(
                    event: events[index],
                    isLast: index == events.length - 1,
                  ),
              ],
            ),
    );
  }
}

class _TimelineEvent extends StatelessWidget {
  final ReturnStatusEvent event;
  final bool isLast;

  const _TimelineEvent({required this.event, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final status = _humanize(event.to);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: AppColors.primaryOrange,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primaryOrange.withValues(alpha: 0.25),
                        blurRadius: 0,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2, color: const Color(0xFFE7E9ED)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    status,
                    style: const TextStyle(
                      color: kNavy,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (event.at != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      _formatDateTime(event.at),
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 11,
                      ),
                    ),
                  ],
                  if (_notEmpty(event.notes)) ...[
                    const SizedBox(height: 5),
                    Text(
                      event.notes!,
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (_notEmpty(event.changedBy)) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Updated by ${event.changedBy}',
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  final String? title;
  final IconData? icon;
  final Widget child;

  const _DetailCard({this.title, this.icon, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE9EBEF)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: AppColors.primaryOrange),
                  const SizedBox(width: 8),
                ],
                Text(
                  title!,
                  style: const TextStyle(
                    color: kNavy,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
          ],
          child,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool multiline;
  final Color? valueColor;

  const _InfoRow({
    required this.label,
    required this.value,
    this.multiline = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 132,
          child: Text(
            label,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: valueColor ?? kNavy,
              fontSize: 12,
              height: multiline ? 1.4 : null,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniInfo extends StatelessWidget {
  final String label;
  final String value;

  const _MiniInfo({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: kNavy,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _ProductImage extends StatelessWidget {
  final String? url;

  const _ProductImage({required this.url});

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(
        color: const Color(0xFFF2F3F5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.inventory_2_outlined, color: Colors.grey),
    );

    if (url == null || url!.isEmpty) return fallback;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: CachedNetworkImage(
        imageUrl: url!,
        width: 76,
        height: 76,
        fit: BoxFit.cover,
        errorWidget: (_, _, _) => fallback,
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

class _DetailError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _DetailError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 54,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 14),
            const Text(
              'Unable to load return details',
              style: TextStyle(
                color: kNavy,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryOrange,
                foregroundColor: Colors.white,
              ),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

bool _hasLogistics(ReturnRequest request) =>
    _notEmpty(request.returnMethod) || _notEmpty(request.pickupInstructions);

bool _hasInspection(ReturnRequest request) =>
    _notEmpty(request.inspectionConditionLabel) ||
    _notEmpty(request.inspectionNotes) ||
    request.inspectedAt != null;

bool _hasResolutionUpdates(ReturnRequest request) =>
    request.exchangeDispatchedAt != null ||
    request.replacementDispatchedAt != null ||
    request.closedAt != null;

bool _notEmpty(String? value) => value != null && value.trim().isNotEmpty;

String _humanize(String? value) {
  if (!_notEmpty(value)) return 'Not specified';
  return value!
      .split('_')
      .map(
        (word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}

String _formatDate(DateTime? date) {
  if (date == null) return 'Unavailable';
  return DateFormat('MMM d, yyyy').format(date.toLocal());
}

String _formatDateTime(DateTime? date) {
  if (date == null) return 'Date unavailable';
  return DateFormat('MMM d, yyyy · h:mm a').format(date.toLocal());
}

Color _statusColor(String status) {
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
