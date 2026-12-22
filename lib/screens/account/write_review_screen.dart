import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../models/review.dart';
import '../../providers/review_provider.dart';

class WriteReviewScreen extends ConsumerStatefulWidget {
  final PendingReviewItem item;

  const WriteReviewScreen({super.key, required this.item});

  @override
  ConsumerState<WriteReviewScreen> createState() => _WriteReviewScreenState();
}

class _WriteReviewScreenState extends ConsumerState<WriteReviewScreen> {
  static const _maxPhotos = 5;
  static const _maxPhotoBytes = 5 * 1024 * 1024;
  static const _allowedExtensions = {'jpg', 'jpeg', 'png', 'webp'};

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final List<File> _photos = [];
  int _rating = 0;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    final remaining = _maxPhotos - _photos.length;
    if (remaining <= 0) {
      _showMessage('You can add up to $_maxPhotos photos.');
      return;
    }

    try {
      final picked = await ImagePicker().pickMultiImage(imageQuality: 85);
      if (!mounted || picked.isEmpty) return;

      final accepted = <File>[];
      var rejectedCount = 0;
      for (final image in picked) {
        final extension = image.path.split('.').last.toLowerCase();
        final file = File(image.path);
        final size = await file.length();
        if (!_allowedExtensions.contains(extension) ||
            size > _maxPhotoBytes ||
            accepted.length >= remaining) {
          rejectedCount++;
          continue;
        }
        accepted.add(file);
      }

      if (!mounted) return;
      setState(() => _photos.addAll(accepted));
      if (rejectedCount > 0) {
        _showMessage(
          'Some photos were skipped. Use JPG, PNG, or WEBP files under 5 MB, up to 5 photos.',
        );
      }
    } catch (error) {
      _showMessage('Could not select photos: $error');
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting || !(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(reviewServiceProvider)
          .submitReview(
            productUuid: widget.item.productId,
            orderItemId: widget.item.id,
            rating: _rating,
            title: _titleController.text.trim().isEmpty
                ? null
                : _titleController.text.trim(),
            body: _bodyController.text.trim().isEmpty
                ? null
                : _bodyController.text.trim(),
            photoFiles: _photos.isEmpty ? null : _photos,
          );
      if (mounted) context.pop(true);
    } catch (error) {
      _showMessage('Could not submit review: $error');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Write a review',
          style: TextStyle(
            color: kNavy,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              _ProductSummary(item: widget.item),
              const SizedBox(height: 14),
              _FormCard(
                title: 'Your rating',
                helper: 'Choose a rating from 1 to 5 stars.',
                child: FormField<int>(
                  initialValue: _rating,
                  validator: (value) => value == null || value < 1 || value > 5
                      ? 'Please select a star rating'
                      : null,
                  builder: (field) => Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          5,
                          (index) => IconButton(
                            tooltip: '${index + 1} stars',
                            onPressed: _isSubmitting
                                ? null
                                : () {
                                    setState(() => _rating = index + 1);
                                    field.didChange(index + 1);
                                  },
                            icon: Icon(
                              index < _rating
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              color: const Color(0xFFFFB800),
                              size: 38,
                            ),
                          ),
                        ),
                      ),
                      if (field.hasError)
                        Text(
                          field.errorText!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _FormCard(
                title: 'Review text',
                helper: 'Title and details are optional.',
                child: Column(
                  children: [
                    TextFormField(
                      controller: _titleController,
                      enabled: !_isSubmitting,
                      maxLength: 200,
                      decoration: _reviewInputDecoration('Title (optional)'),
                      validator: (value) => value != null && value.length > 200
                          ? 'Maximum 200 characters'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _bodyController,
                      enabled: !_isSubmitting,
                      minLines: 4,
                      maxLines: 7,
                      maxLength: 2000,
                      decoration: _reviewInputDecoration(
                        'Your review (optional)',
                      ).copyWith(alignLabelWithHint: true),
                      validator: (value) => value != null && value.length > 2000
                          ? 'Maximum 2000 characters'
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _FormCard(
                title: 'Photos',
                helper:
                    'Optional · Up to 5 JPG, PNG, or WEBP photos, 5 MB each.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _isSubmitting ? null : _pickPhotos,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: Text('Add photos (${_photos.length}/$_maxPhotos)'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: kNavy,
                        side: BorderSide(color: Colors.grey.shade300),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    if (_photos.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 82,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _photos.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (context, index) => _PhotoPreview(
                            file: _photos[index],
                            onRemove: _isSubmitting
                                ? null
                                : () => setState(() => _photos.removeAt(index)),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Colors.grey.shade200)),
          ),
          child: SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryOrange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      'Submit review',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductSummary extends StatelessWidget {
  final PendingReviewItem item;

  const _ProductSummary({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7E9ED)),
      ),
      child: Row(
        children: [
          _ReviewProductImage(image: item.image, size: 66),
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
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Order #${item.orderNumber}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
                const SizedBox(height: 3),
                Text(
                  'Qty ${item.quantity} · ${formatNPR(item.unitPrice)}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  final String title;
  final String helper;
  final Widget child;

  const _FormCard({
    required this.title,
    required this.helper,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7E9ED)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: kNavy,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            helper,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _PhotoPreview extends StatelessWidget {
  final File file;
  final VoidCallback? onRemove;

  const _PhotoPreview({required this.file, this.onRemove});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 82,
      height: 82,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Image.file(file, width: 82, height: 82, fit: BoxFit.cover),
          ),
          Positioned(
            top: 3,
            right: 3,
            child: Material(
              color: Colors.black54,
              shape: const CircleBorder(),
              child: InkWell(
                onTap: onRemove,
                customBorder: const CircleBorder(),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 15,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewProductImage extends StatelessWidget {
  final String? image;
  final double size;

  const _ReviewProductImage({required this.image, required this.size});

  @override
  Widget build(BuildContext context) {
    if (image == null || image!.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFFF2F3F5),
          borderRadius: BorderRadius.circular(11),
        ),
        child: const Icon(Icons.shopping_bag_outlined, color: Colors.grey),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: Image.network(
        image!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
          width: size,
          height: size,
          color: const Color(0xFFF2F3F5),
          child: const Icon(Icons.shopping_bag_outlined, color: Colors.grey),
        ),
      ),
    );
  }
}

InputDecoration _reviewInputDecoration(String label) {
  return InputDecoration(
    labelText: label,
    filled: true,
    fillColor: const Color(0xFFF8F9FA),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Colors.grey.shade300),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Colors.grey.shade300),
    ),
  );
}
