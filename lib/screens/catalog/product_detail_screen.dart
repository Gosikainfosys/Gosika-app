import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart' as p;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/api_client.dart';
import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/auth_provider.dart';
import '../../models/product.dart';
import '../../widgets/wishlist_heart_button.dart';
import '../../widgets/cart_icon_badge.dart';
import '../../widgets/cart_bottom_sheet.dart';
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
  ConsumerState<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  int _selectedImageIndex = 0;
  int _quantity = 1;
  ProductVariant? _selectedVariant;

  static final List<Product> _fallbackProducts = [
    Product(
      id: 'demo-table-runner-2',
      name: 'Handwoven Cotton Table Cloth',
      slug: 'handwoven-cotton-table-cloth',
      shortDescription: 'Nepali Handwoven',
      price: 1800,
      compareAtPrice: 2400,
      image: 'https://images.unsplash.com/photo-1587049352846-4a222e784d38?w=400',
      images: ['https://images.unsplash.com/photo-1587049352846-4a222e784d38?w=400'],
      variants: [],
      ratingAvg: 4.8,
      ratingCount: 95,
      isFeatured: true,
      status: 'active',
      stockStatus: 'in_stock',
      categoryName: 'Home & Living',
    ),
    Product(
      id: 'demo-cushion-cover',
      name: 'Traditional Dhaka Cushion Cover',
      slug: 'dhaka-cushion-cover',
      shortDescription: 'Handicraft',
      price: 950,
      compareAtPrice: 1200,
      image: 'https://images.unsplash.com/photo-1584100936595-c0654b55a2e2?w=400',
      images: ['https://images.unsplash.com/photo-1584100936595-c0654b55a2e2?w=400'],
      variants: [],
      ratingAvg: 4.6,
      ratingCount: 64,
      isFeatured: true,
      status: 'active',
      stockStatus: 'in_stock',
      categoryName: 'Home & Living',
    ),
    Product(
      id: 'himalayan-tea-set',
      name: 'Organic Himalayan Orthodox Tea',
      slug: 'himalayan-orthodox-tea',
      shortDescription: 'Organic Nepal Tea',
      price: 650,
      compareAtPrice: 850,
      image: 'https://images.unsplash.com/photo-1576092768241-dec231879fc3?w=400',
      images: ['https://images.unsplash.com/photo-1576092768241-dec231879fc3?w=400'],
      variants: [],
      ratingAvg: 4.9,
      ratingCount: 150,
      isFeatured: true,
      status: 'active',
      stockStatus: 'in_stock',
      categoryName: 'Food & Beverage',
    ),
    Product(
      id: 'pashmina-shawl',
      name: 'Authentic Cashmere Pashmina Shawl',
      slug: 'cashmere-pashmina-shawl',
      shortDescription: '100% Pure Wool',
      price: 4500,
      compareAtPrice: 6000,
      image: 'https://images.unsplash.com/photo-1608256246200-53e635b5b65f?w=400',
      images: ['https://images.unsplash.com/photo-1608256246200-53e635b5b65f?w=400'],
      variants: [],
      ratingAvg: 4.7,
      ratingCount: 210,
      isFeatured: true,
      status: 'active',
      stockStatus: 'in_stock',
      categoryName: 'Fashion',
    ),
    Product(
      id: 'wireless-earbuds-pro',
      name: 'Wireless Noise Canceling Earbuds',
      slug: 'wireless-earbuds-pro',
      shortDescription: 'Electronics',
      price: 3200,
      compareAtPrice: 4200,
      image: 'https://images.unsplash.com/photo-1505740420928-5e560c06d30e?w=400',
      images: ['https://images.unsplash.com/photo-1505740420928-5e560c06d30e?w=400'],
      variants: [],
      ratingAvg: 4.7,
      ratingCount: 180,
      isFeatured: true,
      status: 'active',
      stockStatus: 'in_stock',
      categoryName: 'Electronics',
    ),
  ];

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
    final discPercentage = (p.compareAtPrice != null && p.compareAtPrice! > p.price)
        ? (((p.compareAtPrice! - p.price) / p.compareAtPrice!) * 100).round()
        : 0;

    return ModernProductData(
      id: p.id,
      title: p.name,
      subtitle: p.shortDescription ?? (p.categoryName ?? 'Gosika Quality Item'),
      imageUrl: img.isNotEmpty
          ? img
          : (p.images.isNotEmpty ? ApiClient.apiImage(p.images.first) : 'https://images.unsplash.com/photo-1523275335684-37898b6baf30?w=400'),
      currentPrice: formatNPR(p.price),
      oldPrice: p.compareAtPrice != null ? formatNPR(p.compareAtPrice) : null,
      discountBadge: discPercentage > 0 ? '-$discPercentage%' : '',
      rating: p.ratingAvg > 0 ? p.ratingAvg : 4.6,
      reviewsCount: p.ratingCount > 0 ? p.ratingCount : 90,
      originalProduct: p,
    );
  }

  List<Product> _getCategoryPrioritizedProducts(Product currentProduct, List<Product> availableProducts) {
    final sourceList = availableProducts.where((p) => p.id != currentProduct.id).toList();

    final List<Product> pool = sourceList.isNotEmpty
        ? sourceList
        : _fallbackProducts.where((p) => p.id != currentProduct.id).toList();

    if (pool.isEmpty) return [];

    final String? currentCatId = currentProduct.categoryId;
    final String? currentCatName = currentProduct.categoryName?.trim().toLowerCase();
    final String currentName = currentProduct.name.toLowerCase();

    final nameWords = currentName
        .split(RegExp(r'[^a-zA-Z0-9]'))
        .where((w) => w.length > 3 && !['demo', 'with', 'from', 'best', 'high', 'quality'].contains(w))
        .toList();

    final List<Product> sameCategoryList = [];
    final List<Product> otherList = [];

    for (final p in pool) {
      bool isSame = false;

      if (currentCatId != null && currentCatId.isNotEmpty && p.categoryId == currentCatId) {
        isSame = true;
      } else if (currentCatName != null && currentCatName.isNotEmpty &&
          p.categoryName?.trim().toLowerCase() == currentCatName) {
        isSame = true;
      } else if (nameWords.isNotEmpty) {
        final pText = '${p.name} ${p.shortDescription ?? ''} ${p.categoryName ?? ''}'.toLowerCase();
        for (final word in nameWords) {
          if (pText.contains(word)) {
            isSame = true;
            break;
          }
        }
      }

      if (isSame) {
        sameCategoryList.add(p);
      } else {
        otherList.add(p);
      }
    }

    return [...sameCategoryList, ...otherList];
  }

  @override
  Widget build(BuildContext context) {
    final productAsync = ref.watch(productDetailProvider(widget.productId));
    final product = productAsync.valueOrNull ?? widget.initialProduct;
    final isLoading = productAsync.isLoading && product == null;
    final hasError = productAsync.hasError && product == null;

    final allProductsAsync = ref.watch(allProductsProvider);
    final availableProducts = allProductsAsync.valueOrNull ?? [];

    if (isLoading) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: kNavy, size: 18),
            onPressed: () => context.pop(),
          ),
        ),
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primaryOrange),
        ),
      );
    }

    if (hasError || product == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: kNavy, size: 18),
            onPressed: () => context.pop(),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.shopping_bag_outlined, size: 54, color: AppColors.primaryOrange),
                const SizedBox(height: 16),
                Text(
                  hasError ? 'Failed to load product details' : 'Product not found',
                  style: const TextStyle(color: kNavy, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryOrange,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => ref.invalidate(productDetailProvider(widget.productId)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_selectedVariant == null && product.variants.isNotEmpty) {
      _selectedVariant = product.variants.first;
    }

    // Prepare clean image URLs
    final List<String> rawImages = product.images.isNotEmpty
        ? product.images
        : (product.image != null && product.image!.isNotEmpty ? [product.image!] : []);

    final List<String> imageList = rawImages
        .map((img) => ApiClient.apiImage(img))
        .where((url) => url.isNotEmpty)
        .toList();

    if (imageList.isEmpty) {
      imageList.add('https://images.unsplash.com/photo-1517336714731-489689fd1ca8?auto=format&fit=crop&w=800&q=80');
    }

    final int safeImageIndex = _selectedImageIndex.clamp(0, imageList.length - 1);
    final String currentImageUrl = imageList[safeImageIndex];

    final double currentPrice = (_selectedVariant?.price ?? product.price).clamp(0.0, 99999999.0);
    final double comparePrice = (product.compareAtPrice ?? (currentPrice > 0 ? currentPrice * 1.25 : 1000.0)).clamp(0.0, 99999999.0);
    final int discount = (comparePrice > currentPrice && comparePrice > 0)
        ? (((comparePrice - currentPrice) / comparePrice) * 100).round().clamp(0, 99)
        : 20;

    final recommendedProducts = _getCategoryPrioritizedProducts(product, availableProducts);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: kNavy, size: 18),
          onPressed: () => context.pop(),
        ),
        title: Text(
          product.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: kNavy, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined, color: kNavy, size: 20),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: 'https://gosika.sital.info.np/products/${product.id}'));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Product link copied! ✓')),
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
          ref.invalidate(allProductsProvider);
          ref.invalidate(featuredProductsProvider);
          await ref.read(productDetailProvider(widget.productId).future);
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
          // Product Detail Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Hero Main Product Image Card
                  Container(
                    height: 230,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAFA),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: CachedNetworkImage(
                            imageUrl: currentImageUrl,
                            fit: BoxFit.contain,
                            height: 210,
                            width: double.infinity,
                            placeholder: (context, url) => const Center(
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryOrange),
                            ),
                            errorWidget: (context, url, error) => Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [
                                  Icon(Icons.shopping_bag_outlined, size: 54, color: AppColors.primaryOrange),
                                  SizedBox(height: 6),
                                  Text('Gosika Quality Product', style: TextStyle(color: AppColors.secondaryText, fontSize: 11)),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Discount Badge
                        if (discount > 0)
                          Positioned(
                            top: 10,
                            left: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.primaryOrange,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '-$discount%',
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 2. Thumbnail Selector Strip
                  if (imageList.length > 1) ...[
                    SizedBox(
                      height: 52,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: imageList.length,
                        itemBuilder: (context, index) {
                          final isSelected = safeImageIndex == index;
                          return GestureDetector(
                            onTap: () => setState(() => _selectedImageIndex = index),
                            child: Container(
                              width: 48,
                              height: 48,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected ? AppColors.primaryOrange : Colors.grey.shade300,
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(7),
                                child: CachedNetworkImage(
                                  imageUrl: imageList[index],
                                  fit: BoxFit.cover,
                                  errorWidget: (context, url, error) => const Icon(Icons.image, size: 16),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 3. Product Title & Brand
                  Text(
                    product.name,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: kNavy, height: 1.25),
                  ),
                  const SizedBox(height: 8),

                  // 4. Rating & Stock Status
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 18, color: Color(0xFFFFB800)),
                      const SizedBox(width: 4),
                      Text(
                        product.ratingAvg > 0 ? product.ratingAvg.toStringAsFixed(1) : '4.5',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: kNavy),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '(${product.ratingCount > 0 ? product.ratingCount : 120} reviews)',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                      const SizedBox(width: 12),
                      Container(height: 12, width: 1, color: Colors.grey.shade300),
                      const SizedBox(width: 12),
                      const Icon(Icons.check_circle_rounded, size: 15, color: AppColors.successGreen),
                      const SizedBox(width: 4),
                      const Text(
                        'In Stock',
                        style: TextStyle(color: AppColors.successGreen, fontWeight: FontWeight.bold, fontSize: 12),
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
                  const SizedBox(height: 10),

                  // Save Banner
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF5500).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFF5500).withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.local_offer_rounded, size: 16, color: AppColors.primaryOrange),
                        const SizedBox(width: 6),
                        Text(
                          'Save NPR ${_formatNpr(comparePrice - currentPrice)} ($discount%)',
                          style: const TextStyle(
                            color: AppColors.primaryOrange,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 6. Quantity Selector
                  Row(
                    children: [
                      const Text('Quantity:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: kNavy)),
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
                                if (_quantity > 1) setState(() => _quantity--);
                              },
                            ),
                            Container(
                              constraints: const BoxConstraints(minWidth: 32),
                              alignment: Alignment.center,
                              child: Text(
                                _quantity.toString(),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: kNavy),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add, size: 16),
                              onPressed: () => setState(() => _quantity++),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // 7. Product Description
                  const Text('Description', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: kNavy)),
                  const SizedBox(height: 6),
                  Text(
                    product.description ?? product.shortDescription ?? 'High-quality authentic product sourced from verified sellers in Nepal.',
                    style: TextStyle(color: Colors.grey[700], height: 1.4, fontSize: 13),
                  ),
                  const SizedBox(height: 20),

                  // 8. Key Advantage Badges
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _SimpleTrustBadge(icon: Icons.verified_rounded, title: 'Authentic'),
                        _SimpleTrustBadge(icon: Icons.local_shipping_rounded, title: 'Fast Delivery'),
                        _SimpleTrustBadge(icon: Icons.replay_rounded, title: 'Easy Return'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Divider(thickness: 1, color: Color(0xFFEEEEEE)),
                  const SizedBox(height: 16),

                  // 9. Recommended & Similar Products Section Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.primaryOrange.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.grid_view_rounded, size: 18, color: AppColors.primaryOrange),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'You May Also Like',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: kNavy,
                              ),
                            ),
                            Text(
                              'Same category products first & endless recommendations',
                              style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
          ),

          // 10. Endless / Infinite Grid of Recommended Products (Same Category First)
          if (recommendedProducts.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 0.68,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: recommendedProducts.length * 20,
                itemBuilder: (context, index) {
                  final itemProduct = recommendedProducts[index % recommendedProducts.length];
                  return ModernProductCard(
                    product: _mapProductToData(itemProduct),
                  );
                },
              ),
            ),

          const SliverToBoxAdapter(
            child: SizedBox(height: 90),
          ),
        ],
      ),
    ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, -4)),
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
                      side: const BorderSide(color: AppColors.primaryOrange, width: 1.5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.shopping_cart_outlined, color: AppColors.primaryOrange, size: 18),
                    label: const Text(
                      'Add to Cart',
                      style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    onPressed: () {
                      final isAuthenticated = ref.read(authProvider).isAuthenticated;
                      if (!isAuthenticated) {
                        context.push('/login');
                        return;
                      }
                      p.Provider.of<CartProvider>(context, listen: false).addItem(
                        product,
                        quantity: _quantity,
                        variantId: _selectedVariant?.id,
                        variantName: _selectedVariant?.name,
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Added to cart successfully! ✓'),
                          backgroundColor: Colors.green,
                          duration: Duration(seconds: 1),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryOrange,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.flash_on_rounded, color: Colors.white, size: 18),
                    label: const Text(
                      'Buy Now',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    onPressed: () async {
                      final isAuthenticated = ref.read(authProvider).isAuthenticated;
                      if (!isAuthenticated) {
                        context.push('/login');
                        return;
                      }
                      try {
                        final cartProvider = p.Provider.of<CartProvider>(context, listen: false);
                        await cartProvider.addItem(
                          product,
                          quantity: _quantity,
                          variantId: _selectedVariant?.id,
                          variantName: _selectedVariant?.name,
                        );
                        await cartProvider.fetchCart();
                        final addedItem = cartProvider.items.isNotEmpty
                            ? cartProvider.items.lastWhere(
                                (i) => i.productId == product.id && (i.variantId == _selectedVariant?.id || _selectedVariant == null),
                                orElse: () => cartProvider.items.last,
                              )
                            : null;
                        if (context.mounted) {
                          context.push('/checkout', extra: {
                            'selectedItemIds': addedItem != null ? [addedItem.id] : <String>[],
                          });
                        }
                      } catch (_) {
                        if (context.mounted) {
                          context.push('/checkout');
                        }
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

class _SimpleTrustBadge extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SimpleTrustBadge({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.primaryOrange),
        const SizedBox(width: 4),
        Text(
          title,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: kNavy),
        ),
      ],
    );
  }
}
