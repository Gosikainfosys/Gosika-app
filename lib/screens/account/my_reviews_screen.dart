import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../models/review.dart';
import '../../providers/review_provider.dart';

class MyReviewsScreen extends ConsumerWidget {
  const MyReviewsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.creamBackground,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
          title: const Text(
            'My Reviews',
            style: TextStyle(
              color: kNavy,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          bottom: const TabBar(
            labelColor: AppColors.primaryOrange,
            unselectedLabelColor: Color(0xFF747B86),
            indicatorColor: AppColors.primaryOrange,
            indicatorWeight: 3,
            labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            tabs: [
              Tab(text: 'To review'),
              Tab(text: 'My reviews'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_PendingReviewsTab(), _SubmittedReviewsTab()],
        ),
      ),
    );
  }
}

class _PendingReviewsTab extends ConsumerWidget {
  const _PendingReviewsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviews = ref.watch(pendingReviewsProvider);
    return reviews.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _ReviewErrorState(
        message: error.toString(),
        onRetry: () =>
            ref.read(pendingReviewsProvider.notifier).fetchPendingReviews(),
      ),
      data: (items) {
        if (items.isEmpty) {
          return _ReviewEmptyState(
            icon: Icons.rate_review_outlined,
            title: 'Nothing to review yet',
            message: 'Products from delivered orders will appear here when they are ready for a review.',
            onRefresh: () =>
                ref.read(pendingReviewsProvider.notifier).fetchPendingReviews(),
          );
        }

        return RefreshIndicator(
          onRefresh: () =>
              ref.read(pendingReviewsProvider.notifier).fetchPendingReviews(),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) => _PendingReviewCard(
              item: items[index],
              onWriteReview: () async {
                final submitted = await context.push<bool>(
                  '/account/reviews/write',
                  extra: items[index],
                );
                if (submitted != true || !context.mounted) return;

                await Future.wait([
                  ref
                      .read(pendingReviewsProvider.notifier)
                      .fetchPendingReviews(),
                  ref.read(customerReviewsProvider.notifier).fetchReviews(),
                ]);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Review submitted. It will appear after moderation.',
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _SubmittedReviewsTab extends ConsumerWidget {
  const _SubmittedReviewsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviews = ref.watch(customerReviewsProvider);
    return reviews.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _ReviewErrorState(
        message: error.toString(),
        onRetry: () =>
            ref.read(customerReviewsProvider.notifier).fetchReviews(),
      ),
      data: (items) {
        if (items.isEmpty) {
          return _ReviewEmptyState(
            icon: Icons.rate_review_outlined,
            title: 'No reviews yet',
            message: 'Your submitted product reviews and their moderation status will show here.',
            onRefresh: () =>
                ref.read(customerReviewsProvider.notifier).fetchReviews(),
          );
        }

        return RefreshIndicator(
          onRefresh: () =>
              ref.read(customerReviewsProvider.notifier).fetchReviews(),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) => _SubmittedReviewCard(
              review: items[index],
              onTap: () => context.push(
                '/account/reviews/${items[index].id}',
                extra: items[index],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PendingReviewCard extends StatelessWidget {
  final PendingReviewItem item;
  final VoidCallback onWriteReview;

  const _PendingReviewCard({required this.item, required this.onWriteReview});

  @override
  Widget build(BuildContext context) {
    final orderNumber = item.orderNumber.isEmpty
        ? item.orderId
        : item.orderNumber;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ProductImage(image: item.image, size: 78),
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
                        color: kNavy,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'Order #$orderNumber',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Qty ${item.quantity} · ${formatNPR(item.unitPrice)} each',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Container(height: 1, color: const Color(0xFFF0F1F3)),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.check_circle_outline_rounded,
                size: 16,
                color: Colors.green.shade700,
              ),
              const SizedBox(width: 6),
              Text(
                _humanize(item.deliveryStatus),
                style: TextStyle(
                  color: Colors.green.shade700,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              SizedBox(
                height: 40,
                child: ElevatedButton.icon(
                  onPressed: onWriteReview,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Write review'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryOrange,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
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
}

class _SubmittedReviewCard extends StatelessWidget {
  final CustomerReview review;
  final VoidCallback onTap;

  const _SubmittedReviewCard({required this.review, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final status = _statusStyle(review.status);
    final date = review.createdAt == null
        ? null
        : DateFormat('MMM d, yyyy').format(review.createdAt!.toLocal());

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ProductImage(image: review.image, size: 70),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          review.productName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: kNavy,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 7),
                        _ReviewStars(rating: review.rating),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StatusChip(label: status.label, color: status.color),
                ],
              ),
              if ((review.title ?? '').trim().isNotEmpty ||
                  (review.body ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                if ((review.title ?? '').trim().isNotEmpty)
                  Text(
                    review.title!.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: kNavy,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if ((review.body ?? '').trim().isNotEmpty) ...[
                  if ((review.title ?? '').trim().isNotEmpty)
                    const SizedBox(height: 4),
                  Text(
                    review.body!.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if (date != null)
                    Text(
                      date,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 11,
                      ),
                    ),
                  if (review.photos.isNotEmpty) ...[
                    if (date != null) const SizedBox(width: 12),
                    Icon(
                      Icons.photo_library_outlined,
                      size: 14,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${review.photos.length}',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 11,
                      ),
                    ),
                  ],
                  const Spacer(),
                  Text(
                    'Details',
                    style: TextStyle(
                      color: AppColors.primaryOrange,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.primaryOrange,
                    size: 18,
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

class _ReviewStars extends StatelessWidget {
  final int rating;

  const _ReviewStars({required this.rating});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var index = 0; index < 5; index++)
          Icon(
            index < rating ? Icons.star_rounded : Icons.star_outline_rounded,
            color: const Color(0xFFFFB800),
            size: 16,
          ),
      ],
    );
  }
}

class _ProductImage extends StatelessWidget {
  final String? image;
  final double size;

  const _ProductImage({required this.image, required this.size});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      color: const Color(0xFFF2F3F5),
      child: const Icon(Icons.shopping_bag_outlined, color: Color(0xFF9AA1AB)),
    );
    if (image == null || image!.isEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: placeholder,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: Image.network(
        image!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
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

class _ReviewEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Future<void> Function() onRefresh;

  const _ReviewEmptyState({
    required this.icon,
    required this.title,
    required this.message,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(32),
        children: [
          const SizedBox(height: 100),
          Icon(icon, size: 54, color: Colors.grey.shade400),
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
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewErrorState extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;

  const _ReviewErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRetry,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(28),
        children: [
          const SizedBox(height: 90),
          Icon(Icons.cloud_off_outlined, size: 52, color: Colors.grey.shade400),
          const SizedBox(height: 14),
          const Text(
            'Could not load reviews',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: kNavy,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            message,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
          const SizedBox(height: 18),
          Center(
            child: OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ),
        ],
      ),
    );
  }
}

({String label, Color color}) _statusStyle(String status) {
  switch (status.toLowerCase()) {
    case 'approved':
      return (label: 'Approved', color: const Color(0xFF16835D));
    case 'rejected':
      return (label: 'Not approved', color: const Color(0xFFC84545));
    case 'hidden':
      return (label: 'Hidden', color: const Color(0xFF6D7480));
    default:
      return (label: 'Pending', color: const Color(0xFFB36A00));
  }
}

String _humanize(String value) {
  if (value.isEmpty) return 'Delivered';
  return value
      .split(RegExp(r'[_\s]+'))
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: const Color(0xFFE7E9ED)),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.025),
        blurRadius: 9,
        offset: const Offset(0, 3),
      ),
    ],
  );
}
