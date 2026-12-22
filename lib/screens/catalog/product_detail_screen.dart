import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart' as p;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_client.dart';
import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/review_provider.dart';
import '../../models/product.dart';
import '../../models/review.dart';
import '../../services/wishlist_service.dart';
import '../../services/review_service.dart';
import '../../widgets/wishlist_heart_button.dart';
import '../../widgets/cart_icon_badge.dart';
import '../../widgets/cart_bottom_sheet.dart';
import '../../widgets/flying_cart_animation.dart';
import '../home/widgets/modern_product_card.dart';

class ProductDetailScreen extends ConsumerStatefulWidget {
  final String productId;
  final Product? initialProduct;

  const ProductDetailScreen({
    super.key,
    required this.productId,
    this.initialProduct,
  });

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  int _selectedImageIndex = 0;
  int _quantity = 1;
  ProductVariant? _selectedVariant;
  final PageController _pageController = PageController();

  bool _isWishlisted = false;
  bool _isCheckingWishlist = false;
  bool _isActionInProgress = false;

  @override
  void initState() {
    super.initState();
    _checkWishlistStatus();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _checkWishlistStatus() async {
    final isAuthenticated = ref.read(authProvider).isAuthenticated;
    if (!isAuthenticated) return;
    setState(() => _isCheckingWishlist = true);
    try {
      final apiClient = ref.read(apiClientProvider);
      final wishlistService = WishlistService(apiClient);
      final status = await wishlistService.checkStatus(widget.productId);
      if (mounted) setState(() => _isWishlisted = status);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isCheckingWishlist = false);
    }
  }

  String _formatNpr(double amount) {
    if (amount.isNaN || amount.isInfinite || amount < 0) return '0';
    try {
      return NumberFormat('#,###').format(amount);
    } catch (_) {
      return amount.toStringAsFixed(0);
    }
  }

  ModernProductData _mapProductToData(Product p) {
    final img = ApiClient.apiImage(p.image);
    final discPercentage =
        (p.compareAtPrice != null && p.compareAtPrice! > p.price)
        ? (((p.compareAtPrice! - p.price) / p.compareAtPrice!) * 100).round()
        : 0;

    return ModernProductData(
      id: p.id,
      title: p.name,
      subtitle: p.shortDescription ?? (p.categoryName ?? 'Gosika Quality Item'),
      imageUrl: img.isNotEmpty
          ? img
          : (p.images.isNotEmpty
                ? ApiClient.apiImage(p.images.first)
                : 'https://images.unsplash.com/photo-1523275335684-37898b6baf30?w=400'),
      currentPrice: formatNPR(p.price),
      oldPrice: p.compareAtPrice != null ? formatNPR(p.compareAtPrice) : null,
      discountBadge: discPercentage > 0 ? '-$discPercentage%' : '',
      rating: p.ratingAvg > 0 ? p.ratingAvg : 4.6,
      reviewsCount: p.ratingCount > 0 ? p.ratingCount : 90,
      originalProduct: p,
    );
  }

  Widget _buildRichDescription(String htmlText) {
    String decoded = htmlText
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&nbsp;', ' ');

    final lines = decoded.split(RegExp(r'(<\/p>|<\/li>|<br\s*\/?>)'));

    List<Widget> widgets = [];
    for (var line in lines) {
      final cleanLine = line.replaceAll(RegExp(r'<[^>]*>'), '').trim();
      if (cleanLine.isNotEmpty) {
        if (line.contains('<li>') || line.contains('<ul>')) {
          widgets.add(
            Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                  const Text(
                    '• ',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryOrange,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      cleanLine,
                      style: TextStyle(
                        color: Colors.grey[700],
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
              ],
            ),
            ),
          );
        } else {
          widgets.add(
            Padding(
            padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                cleanLine,
                style: TextStyle(
                  color: Colors.grey[700],
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
          );
        }
      }
    }

    if (widgets.isEmpty) {
      widgets.add(
        Text(
          decoded.replaceAll(RegExp(r'<[^>]*>'), ''),
          style: TextStyle(color: Colors.grey[700], height: 1.4, fontSize: 13),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  void _showReviewBottomSheet(BuildContext context, Product product) {
    final isAuthenticated = ref.read(authProvider).isAuthenticated;
    if (!isAuthenticated) {
      context.push('/login');
      return;
    }

    int rating = 5;
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    List<File> selectedPhotos = [];
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Container(
          padding: EdgeInsets.only(
            top: 24,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Write a Review',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: kNavy,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Reviewing: ${product.name}',
                  style: const TextStyle(fontSize: 12, color: kMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Rating *',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: kNavy,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: List.generate(5, (index) {
                    final star = index + 1;
                    return IconButton(
                      icon: Icon(
                        star <= rating
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: const Color(0xFFFFB800),
                        size: 32,
                      ),
                      onPressed: () => setSheetState(() => rating = star),
                    );
                  }),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: titleCtrl,
                  decoration: InputDecoration(
                    labelText: 'Headline / Title',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: bodyCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Review details *',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
                const SizedBox(height: 16),
                if (selectedPhotos.isNotEmpty) ...[
                  SizedBox(
                    height: 70,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: selectedPhotos.length,
                      itemBuilder: (c, i) => Stack(
                        children: [
                          Container(
                            width: 70,
                            height: 70,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                selectedPhotos[i],
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            top: 2,
                            right: 10,
                            child: GestureDetector(
                              onTap: () => setSheetState(
                                () => selectedPhotos.removeAt(i),
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                OutlinedButton.icon(
                  onPressed: selectedPhotos.length >= 5
                      ? null
                      : () async {
                    final picker = ImagePicker();
                          final pickedFiles = await picker.pickMultiImage(
                            imageQuality: 80,
                          );
                    if (pickedFiles.isNotEmpty) {
                      setSheetState(() {
                        for (var f in pickedFiles) {
                          if (selectedPhotos.length < 5) {
                            selectedPhotos.add(File(f.path));
                          }
                        }
                      });
                    }
                  },
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: Text('Add Photos (${selectedPhotos.length}/5)'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryOrange,
                    side: const BorderSide(color: AppColors.primaryOrange),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryOrange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                    ),
                    ),
                    onPressed: isSubmitting
                        ? null
                        : () async {
                      if (bodyCtrl.text.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Please write a review comment.',
                                  ),
                                ),
                              );
                        return;
                      }
                      setSheetState(() => isSubmitting = true);
                      try {
                              final reviewService = ref.read(
                                reviewServiceProvider,
                              );
                        await reviewService.submitReview(
                          productUuid: product.id,
                          rating: rating,
                                title: titleCtrl.text.trim().isNotEmpty
                                    ? titleCtrl.text.trim()
                                    : null,
                          body: bodyCtrl.text.trim(),
                                photoFiles: selectedPhotos.isNotEmpty
                                    ? selectedPhotos
                                    : null,
                        );
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                                ref.invalidate(
                                  productReviewsProvider(product.id),
                                );
                                ref.invalidate(pendingReviewsProvider);
                                ref.invalidate(customerReviewsProvider);
                          ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Review submitted for approval! ✓',
                                    ),
                                    backgroundColor: Colors.green,
                                  ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Failed to submit review: $e',
                                    ),
                                    backgroundColor: Colors.red,
                                  ),
                          );
                        }
                      } finally {
                        setSheetState(() => isSubmitting = false);
                      }
                    },
                    child: isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Submit Review',
                            style: TextStyle(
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final productAsync = ref.watch(productDetailProvider(widget.productId));
    final product = productAsync.valueOrNull ?? widget.initialProduct;
    final isLoading = productAsync.isLoading && product == null;
    final hasError = productAsync.hasError && product == null;

    if (isLoading) {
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
        ),
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primaryOrange),
        ),
      );
    }

    if (hasError || product == null || !product.isEligible) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.darkText,
              size: 18,
            ),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/');
              }
            },
          ),
          title: const Text(
            'Product Detail',
            style: TextStyle(
              color: AppColors.darkText,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 64,
                  color: AppColors.secondaryText,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Product Unavailable',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'This product is currently out of stock, unpublished, or unavailable.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.secondaryText,
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/');
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryOrange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Back to Shop',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final categorySlugOrId =
        product.categoryId ?? product.category?.slug ?? 'all';
    final relatedAsync = ref.watch(
      relatedProductsProvider((
        category: categorySlugOrId,
        productId: widget.productId,
      )),
    );
    final relatedProducts = relatedAsync.valueOrNull ?? [];

    final reviewsAsync = ref.watch(productReviewsProvider(widget.productId));

    if (_selectedVariant == null && product.variants.isNotEmpty) {
      _selectedVariant = product.variants.firstWhere(
        (v) => v.isDefault,
        orElse: () => product.variants.first,
      );
    }

    // Images
    final List<String> rawImages = product.images.isNotEmpty
        ? product.images
        : (product.image != null && product.image!.isNotEmpty
              ? [product.image!]
              : []);

    final List<String> imageList = rawImages
        .map((img) => ApiClient.apiImage(img))
        .where((url) => url.isNotEmpty)
        .toList();

    if (imageList.isEmpty) {
      imageList.add(
        'https://images.unsplash.com/photo-1517336714731-489689fd1ca8?auto=format&fit=crop&w=800&q=80',
      );
    }

    final int safeImageIndex = _selectedImageIndex.clamp(
      0,
      imageList.length - 1,
    );

    final double currentPrice = (_selectedVariant?.price ?? product.price)
        .clamp(0.0, 99999999.0);
    final double comparePrice =
        (_selectedVariant?.compareAtPrice ??
                product.compareAtPrice ??
                (currentPrice > 0 ? currentPrice * 1.25 : 1000.0))
            .clamp(0.0, 99999999.0);
    final int discount = (comparePrice > currentPrice && comparePrice > 0)
        ? (((comparePrice - currentPrice) / comparePrice) * 100).round().clamp(
            0,
            99,
          )
        : 20;

    final storeName =
        product.store?['name']?.toString() ??
        product.brand?['name']?.toString() ??
        'GOSIKA Select';
    final storeLocation = product.store?['location']?.toString();
    final int stockQty = _selectedVariant?.quantity ?? product.quantity;
    final bool isOutOfStock =
        (_selectedVariant?.stockStatus ?? product.stockStatus) ==
            'out_of_stock' ||
        stockQty <= 0;

    if (stockQty > 0 && _quantity > stockQty) {
      _quantity = stockQty;
    }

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
        title: Text(
          product.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: kNavy,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined, color: kNavy, size: 20),
            onPressed: () {
              final shareUrl =
                  'https://gosika.sital.info.np/product/${product.id}';
              Clipboard.setData(ClipboardData(text: shareUrl));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Product link copied to clipboard! ✓'),
                  backgroundColor: Colors.green,
                ),
              );
            },
          ),
          WishlistHeartButton(
            productId: product.id,
            showBackground: false,
            size: 20,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12, left: 4),
            child: CartIconBadge(
              onTap: () {
                final isAuthenticated = ref.read(authProvider).isAuthenticated;
                if (!isAuthenticated) {
                  context.push('/login');
                } else {
                  CartBottomSheet.show(context);
                }
              },
              iconColor: kNavy,
              size: 20,
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primaryOrange,
        onRefresh: () async {
          ref.invalidate(productDetailProvider(widget.productId));
          ref.invalidate(productReviewsProvider(widget.productId));
          ref.invalidate(allProductsProvider);
          await ref.read(productDetailProvider(widget.productId).future);
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Swipeable Image Gallery with PageView
                    Container(
                      height: 280,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFAFAFA),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          PageView.builder(
                            controller: _pageController,
                            itemCount: imageList.length,
                            onPageChanged: (idx) =>
                                setState(() => _selectedImageIndex = idx),
                            itemBuilder: (context, index) {
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(15),
                                child: CachedNetworkImage(
                                  imageUrl: imageList[index],
                                  fit: BoxFit.contain,
                                  height: 260,
                                  width: double.infinity,
                                  placeholder: (context, url) => const Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.primaryOrange,
                                    ),
                                  ),
                                  errorWidget: (context, url, error) =>
                                      const Center(
                                        child: Icon(
                                          Icons.image_not_supported_outlined,
                                          size: 48,
                                          color: Colors.grey,
                                  ),
                                  ),
                                ),
                              );
                            },
                          ),
                          // Discount Badge
                          if (discount > 0)
                            Positioned(
                              top: 12,
                              left: 12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryOrange,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '-$discount%',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Thumbnail Selector / Indicator dots
                    if (imageList.length > 1) ...[
                      SizedBox(
                        height: 54,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: imageList.length,
                          itemBuilder: (context, index) {
                            final isSelected = safeImageIndex == index;
                            return GestureDetector(
                              onTap: () {
                                setState(() => _selectedImageIndex = index);
                                _pageController.animateToPage(
                                  index,
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeInOut,
                                );
                              },
                              child: Container(
                                width: 50,
                                height: 50,
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primaryOrange
                                        : Colors.grey.shade300,
                                    width: isSelected ? 2 : 1,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(7),
                                  child: CachedNetworkImage(
                                    imageUrl: imageList[index],
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // 2. Store / Brand badge
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.store_mall_directory_outlined,
                                size: 13,
                                color: kMuted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                storeName,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: kNavy,
                                ),
                              ),
                              if (storeLocation != null &&
                                  storeLocation.isNotEmpty) ...[
                                Text(
                                  ' • $storeLocation',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // 3. Title
                    Text(
                      product.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: kNavy,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // 4. Rating & Stock Status
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 18,
                          color: Color(0xFFFFB800),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          product.ratingAvg > 0
                              ? product.ratingAvg.toStringAsFixed(1)
                              : '4.5',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: kNavy,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '(${product.ratingCount > 0 ? product.ratingCount : 120} reviews)',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          height: 12,
                          width: 1,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(width: 12),
                        Icon(
                          isOutOfStock
                              ? Icons.cancel_rounded
                              : Icons.check_circle_rounded,
                          size: 15,
                          color: isOutOfStock
                              ? Colors.red
                              : AppColors.successGreen,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isOutOfStock
                              ? 'Out of Stock'
                              : (stockQty > 0
                                    ? 'In Stock ($stockQty available)'
                                    : 'In Stock'),
                          style: TextStyle(
                            color: isOutOfStock
                                ? Colors.red
                                : AppColors.successGreen,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // 5. Price Display
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          'NPR ${_formatNpr(currentPrice)}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primaryOrange,
                          ),
                        ),
                        if (comparePrice > currentPrice) ...[
                          const SizedBox(width: 10),
                          Text(
                            'NPR ${_formatNpr(comparePrice)}',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[500],
                              decoration: TextDecoration.lineThrough,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 6. Variants Selector (if variants exist)
                    if (product.variants.isNotEmpty) ...[
                      const Text(
                        'Select Option / Variant:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: kNavy,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: product.variants.map((v) {
                          final isSelected = _selectedVariant?.id == v.id;
                          return ChoiceChip(
                            label: Text(v.name ?? v.sku),
                            selected: isSelected,
                            selectedColor: AppColors.primaryOrange.withValues(
                              alpha: 0.15,
                            ),
                            labelStyle: TextStyle(
                              color: isSelected
                                  ? AppColors.primaryOrange
                                  : kNavy,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(
                                color: isSelected
                                    ? AppColors.primaryOrange
                                    : Colors.grey.shade300,
                                width: isSelected ? 1.5 : 1,
                              ),
                            ),
                            onSelected: (selected) {
                              if (selected) {
                                setState(() => _selectedVariant = v);
                              }
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                    ],

                    // 7. Quantity Selector
                    Row(
                      children: [
                        const Text(
                          'Quantity:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: kNavy,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove, size: 16),
                                onPressed: () {
                                  if (_quantity > 1)
                                    setState(() => _quantity--);
                                },
                              ),
                              Container(
                                constraints: const BoxConstraints(minWidth: 32),
                                alignment: Alignment.center,
                                child: Text(
                                  _quantity.toString(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: kNavy,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add, size: 16),
                                onPressed: () {
                                  if (stockQty <= 0 || _quantity < stockQty) {
                                    setState(() => _quantity++);
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Only $stockQty items available in stock.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // 8. Description Section
                    const Text(
                      'Description',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: kNavy,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildRichDescription(
                      product.description ?? product.shortDescription ?? 'High-quality authentic product sourced from verified sellers in Nepal.',
                    ),
                    const SizedBox(height: 20),

                    // 9. Specifications Section (if specifications exist)
                    if (product.specifications.isNotEmpty) ...[
                      const Text(
                        'Specifications',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: kNavy,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          children: product.specifications.entries.map((e) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      e.key,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.grey[600],
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      e.value?.toString() ?? '',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: kNavy,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],

                    // 10. Customer Reviews Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Customer Reviews',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: kNavy,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              _showReviewBottomSheet(context, product),
                          icon: const Icon(
                            Icons.rate_review_outlined,
                            size: 16,
                          ),
                          label: const Text('Write Review'),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primaryOrange,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    reviewsAsync.when(
                      data: (res) {
                        final reviews = res.data;
                        if (reviews.isEmpty) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.grey[50],
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'No reviews yet for this product. Be the first to write one!',
                              style: TextStyle(color: kMuted, fontSize: 12),
                            ),
                          );
                        }
                        return ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: reviews.length > 3 ? 3 : reviews.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (ctx, i) {
                            final r = reviews[i];
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        r.userName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: kNavy,
                                        ),
                                      ),
                                      Row(
                                        children: List.generate(
                                          5,
                                          (starIdx) => Icon(
                                            starIdx < r.rating
                                                ? Icons.star_rounded
                                                : Icons.star_outline_rounded,
                                          size: 14,
                                          color: const Color(0xFFFFB800),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (r.title != null &&
                                      r.title!.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      r.title!,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                        color: kNavy,
                                      ),
                                    ),
                                  ],
                                  if (r.body != null && r.body!.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      r.body!,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        );
                      },
                      loading: () => const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primaryOrange,
                          ),
                        ),
                      ),
                      error: (_, __) => const SizedBox.shrink(),
                    ),
                    const SizedBox(height: 24),

                    // 11. Shipping & Returns Info
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: const [
                              Icon(
                                Icons.local_shipping_outlined,
                                size: 18,
                                color: AppColors.primaryOrange,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Shipping & Delivery',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: kNavy,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Standard delivery across Nepal within 2-4 business days. Cash on Delivery, eSewa, and Khalti accepted.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                              height: 1.3,
                            ),
                          ),
                          const Divider(height: 20),
                          Row(
                            children: const [
                              Icon(
                                Icons.assignment_return_outlined,
                                size: 18,
                                color: AppColors.primaryOrange,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Returns & Exchange',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: kNavy,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Easy 7-day return and exchange policy for defective or mismatched items.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // 12. Related Products Header
                    if (relatedProducts.isNotEmpty) ...[
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.primaryOrange.withValues(
                                alpha: 0.1,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.grid_view_rounded,
                              size: 18,
                              color: AppColors.primaryOrange,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Related Products',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: kNavy,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ],
                  ],
                ),
              ),
            ),

            // Related Products Grid
            if (relatedProducts.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.68,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: relatedProducts.length,
                  itemBuilder: (context, index) {
                    final itemProduct = relatedProducts[index];
                    return ModernProductCard(
                      product: _mapProductToData(itemProduct),
                    );
                  },
                ),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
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
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isOutOfStock
                          ? Colors.grey
                          : AppColors.primaryOrange,
                      side: BorderSide(
                        color: isOutOfStock
                            ? Colors.grey.shade300
                            : AppColors.primaryOrange,
                        width: 1.5,
                    ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: isOutOfStock || _isActionInProgress
                        ? null
                        : () async {
                      setState(() => _isActionInProgress = true);
                      try {
                              final cartProvider = p.Provider.of<CartProvider>(
                                context,
                                listen: false,
                              );
                        await cartProvider.addItem(
                          product,
                          quantity: _quantity,
                          variantId: _selectedVariant?.id,
                          variantName: _selectedVariant?.name,
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Added to cart successfully! ✓',
                                    ),
                                    backgroundColor: Colors.green,
                                    duration: Duration(seconds: 1),
                                  ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Failed to add to cart: $e'),
                                    backgroundColor: Colors.red,
                                  ),
                          );
                        }
                      } finally {
                              if (mounted)
                                setState(() => _isActionInProgress = false);
                      }
                    },
                    icon: Icon(
                      Icons.shopping_cart_outlined,
                      size: 18,
                      color: isOutOfStock
                          ? Colors.grey
                          : AppColors.primaryOrange,
                    ),
                    label: Text(
                      isOutOfStock ? 'Out of Stock' : 'Add to Cart',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isOutOfStock
                            ? Colors.grey
                            : AppColors.primaryOrange,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isOutOfStock
                          ? Colors.grey.shade300
                          : AppColors.primaryOrange,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(
                      Icons.flash_on_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    label: Text(
                      isOutOfStock ? 'Unavailable' : 'Buy Now',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                    ),
                    ),
                    onPressed: isOutOfStock || _isActionInProgress
                        ? null
                        : () async {
                      setState(() => _isActionInProgress = true);
                      try {
                              final cartProvider = p.Provider.of<CartProvider>(
                                context,
                                listen: false,
                              );
                        await cartProvider.addItem(
                          product,
                          quantity: _quantity,
                          variantId: _selectedVariant?.id,
                          variantName: _selectedVariant?.name,
                        );
                        final addedItem = cartProvider.items.isNotEmpty
                            ? cartProvider.items.lastWhere(
                                      (i) =>
                                          i.productId == product.id &&
                                          (i.variantId ==
                                                  _selectedVariant?.id ||
                                              _selectedVariant == null),
                                orElse: () => cartProvider.items.last,
                              )
                            : null;
                        if (context.mounted) {
                                context.push(
                                  '/checkout',
                                  extra: {
                                    'selectedItemIds': addedItem != null
                                        ? [addedItem.id]
                                        : <String>[],
                                  },
                                );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Buy Now failed: $e'),
                                    backgroundColor: Colors.red,
                                  ),
                          );
                        }
                      } finally {
                              if (mounted)
                                setState(() => _isActionInProgress = false);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
