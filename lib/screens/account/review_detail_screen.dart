import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../models/review.dart';

class ReviewDetailScreen extends StatelessWidget {
  final CustomerReview review;

  const ReviewDetailScreen({super.key, required this.review});

  @override
  Widget build(BuildContext context) {
    final status = _reviewStatus(review.status);
    final submittedDate = review.createdAt == null
        ? null
        : DateFormat('MMM d, yyyy · h:mm a')
              .format(review.createdAt!.toLocal());

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Review details',
          style: TextStyle(
            color: kNavy,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _ProductCard(review: review),
            const SizedBox(height: 14),
            _DetailCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Your review',
                          style: TextStyle(
                            color: kNavy,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      _StatusPill(label: status.label, color: status.color),
                    ],
                  ),
                  if (submittedDate != null) ...[
                    const SizedBox(height: 5),
                    Text(
                      'Submitted $submittedDate',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _RatingStars(rating: review.rating),
                  if ((review.title ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      review.title!.trim(),
                      style: const TextStyle(
                        color: kNavy,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if ((review.body ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      review.body!.trim(),
                      style: TextStyle(
                        color: Colors.grey.shade800,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            _StatusMessage(status: review.status),
            if (review.photos.isNotEmpty) ...[
              const SizedBox(height: 14),
              _DetailCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Photos',
                      style: TextStyle(
                        color: kNavy,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 96,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: review.photos.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, index) => _ReviewPhoto(
                          imageUrl: review.photos[index],
                          onTap: () =>
                              _showPhoto(context, review.photos[index]),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if ((review.reply ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 14),
              _DetailCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.storefront_outlined,
                          color: AppColors.primaryOrange,
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Store response',
                          style: TextStyle(
                            color: kNavy,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      review.reply!.trim(),
                      style: TextStyle(
                        color: Colors.grey.shade800,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showPhoto(BuildContext context, String imageUrl) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(14),
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white,
                    size: 48,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  final CustomerReview review;

  const _ProductCard({required this.review});

  @override
  Widget build(BuildContext context) {
    return _DetailCard(
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: review.image == null || review.image!.isEmpty
                ? Container(
                    width: 76,
                    height: 76,
                    color: const Color(0xFFF2F3F5),
                    child: const Icon(
                      Icons.shopping_bag_outlined,
                      color: Colors.grey,
                    ),
                  )
                : Image.network(
                    review.image!,
                    width: 76,
                    height: 76,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 76,
                      height: 76,
                      color: const Color(0xFFF2F3F5),
                      child: const Icon(
                        Icons.shopping_bag_outlined,
                        color: Colors.grey,
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 13),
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
                  ),
                ),
                const SizedBox(height: 8),
                _RatingStars(rating: review.rating, compact: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusMessage extends StatelessWidget {
  final String status;

  const _StatusMessage({required this.status});

  @override
  Widget build(BuildContext context) {
    final message = switch (status.toLowerCase()) {
      'approved' => (
        'Review approved',
        'Your review is approved and may be shown on the product page.',
        const Color(0xFF16835D),
      ),
      'rejected' => (
        'Review not approved',
        'This review was not approved for publication.',
        const Color(0xFFC84545),
      ),
      'hidden' => (
        'Review hidden',
        'This review is not currently visible on the product page.',
        const Color(0xFF6D7480),
      ),
      _ => (
        'Under review',
        'Your review is awaiting moderation before it can appear publicly.',
        const Color(0xFFB36A00),
      ),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: message.$3.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: message.$3.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: message.$3, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message.$1,
                  style: TextStyle(
                    color: message.$3,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message.$2,
                  style: TextStyle(
                    color: Colors.grey.shade800,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewPhoto extends StatelessWidget {
  final String imageUrl;
  final VoidCallback onTap;

  const _ReviewPhoto({required this.imageUrl, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          imageUrl,
          width: 96,
          height: 96,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            width: 96,
            height: 96,
            color: const Color(0xFFF2F3F5),
            child: const Icon(Icons.broken_image_outlined, color: Colors.grey),
          ),
        ),
      ),
    );
  }
}

class _RatingStars extends StatelessWidget {
  final int rating;
  final bool compact;

  const _RatingStars({required this.rating, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < 5; index++)
          Icon(
            index < rating ? Icons.star_rounded : Icons.star_outline_rounded,
            color: const Color(0xFFFFB800),
            size: compact ? 17 : 22,
          ),
        if (!compact) ...[
          const SizedBox(width: 7),
          Text(
            '$rating/5',
            style: TextStyle(
              color: Colors.grey.shade700,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}

class _DetailCard extends StatelessWidget {
  final Widget child;

  const _DetailCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7E9ED)),
      ),
      child: child,
    );
  }
}

({String label, Color color}) _reviewStatus(String rawStatus) {
  switch (rawStatus.toLowerCase()) {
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

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusPill({required this.label, required this.color});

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
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
