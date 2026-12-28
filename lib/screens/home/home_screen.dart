import 'package:flutter/material.dart' hide Banner;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer/shimmer.dart';

import '../../core/api_client.dart';
import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/deal_product.dart';
import '../../models/product.dart';
import '../../providers/auth_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/cart_icon_badge.dart';
import '../../widgets/cart_bottom_sheet.dart';
import '../../widgets/hanging_search_filter_overlay.dart';
import 'widgets/category_carousel.dart';
import 'widgets/home_search_bar.dart';
import 'widgets/modern_product_card.dart';
import 'widgets/promo_banner.dart';
import 'widgets/section_header.dart';
import 'widgets/trust_banner.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final GlobalKey _cartIconKey = GlobalKey();
  late ScrollController _scrollController;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _minPriceController = TextEditingController();
  final TextEditingController _maxPriceController = TextEditingController();

  // Overlay & Search/Filter state
  bool _isOverlayOpen = false;
  bool _isFilterTab = false;
  String _searchQuery = '';
  String _selectedSort = 'Relevance';

  RangeValues _priceRangeValues = const RangeValues(0, 150000);
  int? _selectedRating;
  final Set<String> _selectedBrands = {};
  final Set<String> _selectedCategories = {};

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()
      ..addListener(() {
        if (_isOverlayOpen) setState(() {});
      });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    _minPriceController.dispose();
    _maxPriceController.dispose();
    super.dispose();
  }

  ModernProductData _mapDealProduct(DealProduct deal) {
    final img = ApiClient.apiImage(deal.imageUrl);
    final disc = deal.discountPercentage > 0
        ? '-${deal.discountPercentage}%'
        : '';

    final product = Product(
      id: deal.id,
      name: deal.name,
      slug: deal.slug,
      shortDescription: deal.brandName,
      price: deal.price,
      compareAtPrice: deal.compareAtPrice,
      image: img,
      images: img.isNotEmpty ? [img] : [],
      variants: [],
      ratingAvg: deal.ratingAvg,
      ratingCount: deal.ratingCount,
      isFeatured: false,
      status: deal.status.isNotEmpty ? deal.status : 'published',
      stockStatus: deal.stockStatus,
    );

    return ModernProductData(
      id: deal.id,
      title: deal.name,
      subtitle: deal.brandName ?? 'Best Deal',
      imageUrl: img,
      currentPrice: formatNPR(deal.price),
      oldPrice: deal.compareAtPrice != null
          ? formatNPR(deal.compareAtPrice)
          : null,
      discountBadge: disc,
      rating: deal.ratingAvg > 0 ? deal.ratingAvg : 4.5,
      reviewsCount: deal.ratingCount > 0 ? deal.ratingCount : 120,
      originalProduct: product,
    );
  }

  ModernProductData _mapProduct(Product product) {
    final img = ApiClient.apiImage(product.image);
    final discPercentage =
        (product.compareAtPrice != null &&
            product.compareAtPrice! > product.price)
        ? (((product.compareAtPrice! - product.price) /
                      product.compareAtPrice!) *
                  100)
              .round()
        : 0;

    return ModernProductData(
      id: product.id,
      title: product.name,
      subtitle:
          product.shortDescription ?? (product.categoryName ?? 'Featured Item'),
      imageUrl: img,
      currentPrice: formatNPR(product.price),
      oldPrice: product.compareAtPrice != null
          ? formatNPR(product.compareAtPrice)
          : null,
      discountBadge: discPercentage > 0 ? '-$discPercentage%' : '',
      rating: product.ratingAvg > 0 ? product.ratingAvg : 4.6,
      reviewsCount: product.ratingCount > 0 ? product.ratingCount : 90,
      originalProduct: product,
    );
  }

  void _openOverlay({bool isFilter = false}) {
    setState(() {
      _isOverlayOpen = true;
      _isFilterTab = isFilter;
    });
  }

  void _openSearchOverlayAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openOverlay(isFilter: false);
    });
  }

  void _closeOverlay() {
    setState(() {
      _isOverlayOpen = false;
    });
  }

  void _resetFilters() {
    setState(() {
      _searchController.clear();
      _minPriceController.clear();
      _maxPriceController.clear();
      _searchQuery = '';
      _selectedSort = 'Relevance';
      _priceRangeValues = const RangeValues(0, 150000);
      _selectedRating = null;
      _selectedBrands.clear();
      _selectedCategories.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final mediaTopPadding = MediaQuery.viewPaddingOf(context).top;
    final screenHeight = MediaQuery.sizeOf(context).height;

    // Real API state subscriptions
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final notificationAsync = ref.watch(notificationListProvider);

    final bannersAsync = ref.watch(bannersProvider);
    final campaignsAsync = ref.watch(campaignsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final brandsAsync = ref.watch(brandsProvider);
    final dealsAsync = ref.watch(dealsProvider);
    final featuredAsync = ref.watch(featuredProductsProvider);
    final allProductsAsync = ref.watch(allProductsProvider);

    final bool isAuthenticated = authState.isAuthenticated;

    // Real API User Info
    final String userName = isAuthenticated && user != null
        ? (user.fullName.isNotEmpty
              ? user.fullName
              : (user.firstName.isNotEmpty ? user.firstName : 'User'))
        : 'Guest';

    final String? userAvatarUrl = isAuthenticated ? user?.avatarUrl : null;

    final int notificationCount = isAuthenticated
        ? (notificationAsync.value?.unreadCount ?? 0)
        : 0;

    final bool isSearchingOrFiltered =
        _searchQuery.isNotEmpty ||
        _selectedBrands.isNotEmpty ||
        _selectedCategories.isNotEmpty ||
        _selectedRating != null ||
        _priceRangeValues.start > 0 ||
        _priceRangeValues.end < 150000;

    // Calculate exact bottom position of the search box dynamically
    final double maxScrollable = 56.0 + 6.0;
    final double currentOffset = _scrollController.hasClients
        ? _scrollController.offset
        : 0.0;
    final double progress = (currentOffset / maxScrollable).clamp(0.0, 1.0);
    final double currentSearchTop =
        (mediaTopPadding + 56.0 + 6.0) * (1.0 - progress) +
        (mediaTopPadding + 6.0) * progress;
    final double overlayTop = currentSearchTop + 46.0;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: AppColors.creamBackground,
      body: Stack(
        children: [
          RefreshIndicator(
            color: AppColors.primaryOrange,
            onRefresh: () async {
              ref.invalidate(bannersProvider);
              ref.invalidate(campaignsProvider);
              ref.invalidate(categoriesProvider);
              ref.invalidate(brandsProvider);
              ref.invalidate(dealsProvider);
              ref.invalidate(featuredProductsProvider);
              ref.invalidate(allProductsProvider);
              ref.invalidate(notificationListProvider);
            },
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                // 1. PINNED COLLAPSING HEADER WITH SMOOTH SEARCH & CART SLIDING ANIMATION
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _CollapsingSearchCartHeaderDelegate(
                    topPadding: mediaTopPadding,
                    cartIconKey: _cartIconKey,
                    userName: userName,
                    userAvatarUrl: userAvatarUrl,
                    notificationCount: notificationCount,
                    isLoggedIn: isAuthenticated,
                    searchController: _searchController,
                    onSearchTap: _openSearchOverlayAfterFrame,
                    onSearchChanged: (val) {
                      setState(() {
                        _searchQuery = val;
                        _isOverlayOpen = true;
                        _isFilterTab = false;
                      });
                    },
                    onFilterTap: () => _openOverlay(isFilter: true),
                    onProfileTap: () {
                      if (!isAuthenticated) {
                        context.push('/login');
                      } else {
                        context.push('/account');
                      }
                    },
                    onNotificationTap: () {
                      if (!isAuthenticated) {
                        context.push('/login');
                      } else {
                        context.push('/notifications');
                      }
                    },
                    onCartTap: () {
                      if (!isAuthenticated) {
                        context.push('/login');
                      } else {
                        CartBottomSheet.show(context);
                      }
                    },
                  ),
                ),

                // 2. MAIN SCROLLABLE CONTENT
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 110),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 12),

                        // ACTIVE SEARCH & FILTER RESULTS HEADER & CHIPS
                        if (isSearchingOrFiltered) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Search Results for "${_searchQuery.isNotEmpty ? _searchQuery : 'Filter Results'}"',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.darkText,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      const Text(
                                        'Showing products matching filters',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.secondaryText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => _openOverlay(isFilter: true),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.paleOrange,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: AppColors.primaryOrange
                                            .withValues(alpha: 0.3),
                                      ),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(
                                          Icons.tune_rounded,
                                          size: 14,
                                          color: AppColors.primaryOrange,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Filter',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primaryOrange,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                PopupMenuButton<String>(
                                  initialValue: _selectedSort,
                                  onSelected: (val) =>
                                      setState(() => _selectedSort = val),
                                  itemBuilder: (context) =>
                                      [
                                        'Relevance',
                                        'Price: Low to High',
                                        'Price: High to Low',
                                        'Top Rated',
                                      ].map((s) {
                                        return PopupMenuItem(
                                          value: s,
                                          child: Text(
                                            s,
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF3F4F6),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(
                                          Icons.swap_vert_rounded,
                                          size: 14,
                                          color: AppColors.darkText,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Sort',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.darkText,
                                          ),
                                        ),
                                        Icon(
                                          Icons.arrow_drop_down_rounded,
                                          size: 16,
                                          color: AppColors.darkText,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),

                          // Applied Filter Chips Row
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                if (_priceRangeValues.start > 0 ||
                                    _priceRangeValues.end < 150000)
                                  _buildActiveFilterChip(
                                    'Price: NPR ${(_priceRangeValues.start / 1000).round()}k – ${(_priceRangeValues.end / 1000).round()}k',
                                    () => setState(
                                      () => _priceRangeValues =
                                          const RangeValues(0, 150000),
                                    ),
                                  ),
                                if (_selectedRating != null)
                                  _buildActiveFilterChip(
                                    '★ $_selectedRating+ Rating',
                                    () =>
                                        setState(() => _selectedRating = null),
                                  ),
                                ..._selectedBrands.map(
                                  (b) => _buildActiveFilterChip(
                                    'Brand: $b',
                                    () {
                                      setState(() => _selectedBrands.remove(b));
                                    },
                                  ),
                                ),
                                ..._selectedCategories.map(
                                  (c) => _buildActiveFilterChip('Cat: $c', () {
                                    setState(
                                      () => _selectedCategories.remove(c),
                                    );
                                  }),
                                ),
                                TextButton.icon(
                                  onPressed: _resetFilters,
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    size: 13,
                                    color: AppColors.primaryOrange,
                                  ),
                                  label: const Text(
                                    'Clear All',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primaryOrange,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // HERO CAMPAIGN BANNER SECTION WITH REAL PRODUCTION CAMPAIGNS (/api/v1/campaigns)
                        if (!isSearchingOrFiltered) ...[
                          campaignsAsync.when(
                            data: (campaigns) => PromoBanner(
                              campaigns: campaigns,
                              banners: bannersAsync.value,
                            ),
                            loading: () => Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                height: 195,
                                decoration: BoxDecoration(
                                  color: AppColors.white,
                                  borderRadius: BorderRadius.circular(22),
                                ),
                              ),
                            ),
                            error: (err, stack) =>
                                PromoBanner(banners: bannersAsync.value),
                          ),

                          const SizedBox(height: 16),

                          // TRUST / ADVANTAGE BANNER (2x2 Grid)
                          const TrustBanner(),

                          const SizedBox(height: 20),

                          // SHOP BY CATEGORIES SECTION
                          SectionHeader(
                            title: 'Shop by Categories',
                            showOrangeBar: true,
                            actionText: 'View All',
                            onSeeAllTap: () => context.push('/shop'),
                          ),
                          const SizedBox(height: 12),

                          categoriesAsync.when(
                            data: (categories) =>
                                CategoryCarousel(apiCategories: categories),
                            loading: () => const CategoryCarousel(),
                            error: (err, stack) => const CategoryCarousel(),
                          ),

                          const SizedBox(height: 22),

                          // TODAY'S DEALS SECTION
                          SectionHeader(
                            title: "Today's Deals",
                            iconEmoji: '🔥',
                            actionText: 'See All',
                            onSeeAllTap: () => context.push('/shop'),
                          ),
                          const SizedBox(height: 12),

                          dealsAsync.when(
                            data: (deals) {
                              final list = deals
                                  .where((d) => d.isEligible)
                                  .map(_mapDealProduct)
                                  .toList();
                              if (list.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              return SizedBox(
                                height: 256,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  itemCount: list.length,
                                  itemBuilder: (context, index) {
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      child: ModernProductCard(
                                        product: list[index],
                                        cartIconKey: _cartIconKey,
                                      ),
                                    );
                                  },
                                ),
                              );
                            },
                            loading: () => SizedBox(
                              height: 256,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                itemCount: 4,
                                itemBuilder: (context, index) {
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: Shimmer.fromColors(
                                      baseColor: Colors.grey[300]!,
                                      highlightColor: Colors.grey[100]!,
                                      child: Container(
                                        width: 175,
                                        decoration: BoxDecoration(
                                          color: AppColors.white,
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            error: (err, stack) => const SizedBox.shrink(),
                          ),

                          const SizedBox(height: 22),
                        ],

                        // FEATURED PRODUCTS / SEARCH RESULTS GRID SECTION
                        SectionHeader(
                          title: isSearchingOrFiltered
                              ? 'Search Products'
                              : 'Featured Products',
                          iconEmoji: isSearchingOrFiltered ? '🔍' : '👑',
                          actionText: 'See All',
                          onSeeAllTap: () => context.push('/shop'),
                        ),
                        const SizedBox(height: 12),

                        featuredAsync.when(
                          data: (products) {
                            final list = _getFilteredProductList(
                              products
                                  .where((p) => p.isEligible)
                                  .map(_mapProduct)
                                  .toList(),
                            );

                            if (list.isEmpty) {
                              return const Padding(
                                padding: EdgeInsets.all(24),
                                child: Center(
                                  child: Text(
                                    'No featured products available.',
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                ),
                              );
                            }

                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: list.length,
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      childAspectRatio: 0.68,
                                      crossAxisSpacing: 8,
                                      mainAxisSpacing: 8,
                                    ),
                                itemBuilder: (context, index) {
                                  return ModernProductCard(
                                    product: list[index],
                                    cartIconKey: _cartIconKey,
                                  );
                                },
                              ),
                            );
                          },
                          loading: () => Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: 4,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    childAspectRatio: 0.68,
                                    crossAxisSpacing: 8,
                                    mainAxisSpacing: 8,
                                  ),
                              itemBuilder: (context, index) {
                                return Shimmer.fromColors(
                                  baseColor: Colors.grey[300]!,
                                  highlightColor: Colors.grey[100]!,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: AppColors.white,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          error: (err, stack) => const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(
                              child: Text(
                                'Unable to load featured products.',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 22),

                        // EXPLORE ALL PRODUCTS GRID SECTION HEADER
                        if (!isSearchingOrFiltered) ...[
                          SectionHeader(
                            title: 'Explore Products',
                            iconEmoji: '🛍️',
                            actionText: 'View All',
                            onSeeAllTap: () => context.push('/shop'),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ],
                    ),
                  ),
                ),

                // 3. EXPLORE PRODUCTS INFINITE SLIVER GRID
                if (!isSearchingOrFiltered)
                  allProductsAsync.when(
                    data: (products) {
                      final list = products
                          .where((p) => p.isEligible)
                          .map(_mapProduct)
                          .toList();
                      if (list.isEmpty)
                        return const SliverToBoxAdapter(
                          child: SizedBox.shrink(),
                        );

                      return SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        sliver: SliverGrid.builder(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                childAspectRatio: 0.68,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                              ),
                          itemCount: list.length,
                          itemBuilder: (context, index) {
                            return ModernProductCard(
                              product: list[index],
                              cartIconKey: _cartIconKey,
                            );
                          },
                        ),
                      );
                    },
                    loading: () => SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: 4,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                childAspectRatio: 0.68,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                              ),
                          itemBuilder: (context, index) {
                            return Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.white,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    error: (err, stack) =>
                        const SliverToBoxAdapter(child: SizedBox.shrink()),
                  ),

                const SliverToBoxAdapter(child: SizedBox(height: 110)),
              ],
            ),
          ),

          // Hanging Search & Filter Overlay Div anchored EXACTLY below sticky search box in its own position
          if (_isOverlayOpen)
            Positioned(
              top: overlayTop,
              left: 0,
              right: 0,
              bottom: 0,
              child: Builder(
                builder: (overlayContext) {
                  final keyboardHeight =
                      MediaQuery.viewInsetsOf(overlayContext).bottom;
                  final availableOverlayHeight =
                      (screenHeight - overlayTop - keyboardHeight - 12).clamp(
                        120.0,
                        screenHeight * 0.70,
                      );

                  return Stack(
                    children: [
                      Positioned.fill(
                        bottom: keyboardHeight,
                        child: GestureDetector(
                          onTap: _closeOverlay,
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            color: Colors.black.withValues(alpha: 0.3),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          constraints: BoxConstraints(
                            maxHeight: availableOverlayHeight,
                          ),
                          child: SingleChildScrollView(
                            child: HangingSearchFilterOverlay(
                              isFilterTab: _isFilterTab,
                              searchQuery: _searchQuery,
                              searchController: _searchController,
                              minPriceController: _minPriceController,
                              maxPriceController: _maxPriceController,
                              priceRangeValues: _priceRangeValues,
                              selectedRating: _selectedRating,
                              selectedBrands: _selectedBrands,
                              selectedCategories: _selectedCategories,
                              categories: categoriesAsync.value ?? [],
                              brands: brandsAsync.value ?? [],
                              products: allProductsAsync.value ?? [],
                              onFilterTabChanged: (isFilter) {
                                setState(() => _isFilterTab = isFilter);
                              },
                              onSearchQueryChanged: (query) {
                                setState(() => _searchQuery = query);
                              },
                              onPriceRangeChanged: (range) {
                                setState(() => _priceRangeValues = range);
                              },
                              onRatingChanged: (rating) {
                                setState(() => _selectedRating = rating);
                              },
                              onReset: _resetFilters,
                              onClose: _closeOverlay,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  List<ModernProductData> _getFilteredProductList(
    List<ModernProductData> sourceList,
  ) {
    return sourceList.where((p) {
      if (_searchQuery.isNotEmpty &&
          !p.title.toLowerCase().contains(_searchQuery.toLowerCase())) {
        return false;
      }
      if (_selectedRating != null && p.rating < _selectedRating!) {
        return false;
      }
      return true;
    }).toList();
  }

  Widget _buildActiveFilterChip(String label, VoidCallback onRemove) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.paleOrange,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.primaryOrange.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.primaryOrange,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onRemove,
            child: const Icon(
              Icons.close_rounded,
              size: 14,
              color: AppColors.primaryOrange,
            ),
          ),
        ],
      ),
    );
  }
}

// Collapsing Header Delegate for smooth scrolling interpolation of Search Bar & Header
class _CollapsingSearchCartHeaderDelegate
    extends SliverPersistentHeaderDelegate {
  final double topPadding;
  final GlobalKey cartIconKey;
  final String userName;
  final String? userAvatarUrl;
  final int notificationCount;
  final bool isLoggedIn;
  final TextEditingController searchController;
  final VoidCallback onSearchTap;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onFilterTap;
  final VoidCallback onProfileTap;
  final VoidCallback onNotificationTap;
  final VoidCallback onCartTap;

  _CollapsingSearchCartHeaderDelegate({
    required this.topPadding,
    required this.cartIconKey,
    required this.userName,
    this.userAvatarUrl,
    required this.notificationCount,
    required this.isLoggedIn,
    required this.searchController,
    required this.onSearchTap,
    required this.onSearchChanged,
    required this.onFilterTap,
    required this.onProfileTap,
    required this.onNotificationTap,
    required this.onCartTap,
  });

  static const double _headerHeight = 56.0;
  static const double _searchBarHeight = 46.0;
  static const double _bottomPadding = 8.0;

  @override
  double get minExtent => topPadding + _searchBarHeight + 12.0;

  @override
  double get maxExtent =>
      topPadding + _headerHeight + _searchBarHeight + _bottomPadding + 10.0;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final double maxScrollable = maxExtent - minExtent;
    final double progress = maxScrollable > 0
        ? (shrinkOffset / maxScrollable).clamp(0.0, 1.0)
        : 0.0;

    // Profile header collapses & fades out
    final double profileOpacity = (1.0 - progress * 1.8).clamp(0.0, 1.0);

    // Interpolate search bar position & width
    final double searchTop =
        (topPadding + _headerHeight + 6) * (1.0 - progress) +
        (topPadding + 6) * progress;
    final double searchRightMargin = 16.0 * (1.0 - progress) + 68.0 * progress;

    // Interpolate Cart Button position & sliding
    final double cartTop =
        (topPadding + 12) * (1.0 - progress) + (topPadding + 6) * progress;
    final double cartRight = 64.0 * (1.0 - progress) + 16.0 * progress;

    return Container(
      color: AppColors.creamBackground,
      child: Stack(
        children: [
          // 1. User Profile Header (Avatar with Green Online Dot, Greeting, Notification Bell)
          if (profileOpacity > 0)
            Positioned(
              top: topPadding + 4,
              left: 16,
              right: 16,
              height: _headerHeight,
              child: Opacity(
                opacity: profileOpacity,
                child: Row(
                  children: [
                    // Profile Avatar Stack with Green Online Indicator
                    GestureDetector(
                      onTap: onProfileTap,
                      child: Stack(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.primaryOrange.withValues(
                                alpha: 0.1,
                              ),
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x14000000),
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: isLoggedIn
                                ? (userAvatarUrl != null &&
                                          userAvatarUrl!.isNotEmpty
                                      ? Image.network(
                                          userAvatarUrl!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (
                                            context,
                                            error,
                                            stackTrace,
                                          ) => _buildFallbackAvatar(userName),
                                        )
                                      : _buildFallbackAvatar(userName))
                                : _buildGuestAvatar(),
                          ),
                          if (isLoggedIn)
                            Positioned(
                              right: 1,
                              bottom: 1,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF22C55E,
                                  ), // Green Online Dot
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),

                    // Greeting Column: "Hello," & "Sital Mahato 👋"
                    Expanded(
                      child: GestureDetector(
                        onTap: onProfileTap,
                        behavior: HitTestBehavior.opaque,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Hello,',
                              style: AppTextStyles.bodySmall.copyWith(
                                fontSize: 12,
                                color: AppColors.secondaryText,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    isLoggedIn ? userName : 'Welcome to Gosika',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.heading2.copyWith(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.darkText,
                                    ),
                                  ),
                                ),
                                if (isLoggedIn) ...[
                                  const SizedBox(width: 4),
                                  const Text(
                                    '👋',
                                    style: TextStyle(fontSize: 15),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Notification Bell Circle Button
                    GestureDetector(
                      onTap: onNotificationTap,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              color: AppColors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x12000000),
                                  blurRadius: 8,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.notifications_outlined,
                              color: AppColors.darkText,
                              size: 20,
                            ),
                          ),
                          if (notificationCount > 0)
                            Positioned(
                              top: -2,
                              right: -2,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryOrange,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Color(0x30FF5A00),
                                      blurRadius: 4,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 16,
                                  minHeight: 16,
                                ),
                                child: Text(
                                  '$notificationCount',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // 3. Smoothly sliding & Contracting Main Search Bar
          Positioned(
            top: searchTop,
            left: 16,
            right: searchRightMargin,
            height: _searchBarHeight,
            child: HomeSearchBar(
              controller: searchController,
              hintText: 'Would you like to buy something?',
              height: _searchBarHeight,
              onTap: onSearchTap,
              onChanged: onSearchChanged,
              onFilterTap: onFilterTap,
              margin: EdgeInsets.zero,
            ),
          ),

          // 4. Smoothly sliding Cart Button
          Positioned(
            top: cartTop,
            right: cartRight,
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: AppColors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x12000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: CartIconBadge(
                  iconKey: cartIconKey,
                  onTap: onCartTap,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuestAvatar() {
    return Container(
      color: AppColors.primaryOrange.withValues(alpha: 0.15),
      alignment: Alignment.center,
      child: const Icon(
        Icons.person_outline_rounded,
        color: AppColors.primaryOrange,
        size: 22,
      ),
    );
  }

  Widget _buildFallbackAvatar(String name) {
    final parts = name.trim().split(' ').where((p) => p.isNotEmpty).toList();
    final initials = parts.length >= 2
        ? '${parts[0][0]}${parts[1][0]}'
        : (parts.isNotEmpty ? parts[0][0] : 'U');

    return Container(
      color: AppColors.primaryOrange.withValues(alpha: 0.15),
      alignment: Alignment.center,
      child: Text(
        initials.toUpperCase(),
        style: const TextStyle(
          color: AppColors.primaryOrange,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(
    covariant _CollapsingSearchCartHeaderDelegate oldDelegate,
  ) {
    return topPadding != oldDelegate.topPadding ||
        userName != oldDelegate.userName ||
        isLoggedIn != oldDelegate.isLoggedIn ||
        userAvatarUrl != oldDelegate.userAvatarUrl ||
        notificationCount != oldDelegate.notificationCount;
  }
}
