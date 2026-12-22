import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../models/product.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/hanging_search_filter_overlay.dart';
import '../home/widgets/home_search_bar.dart';

class CategoryScreen extends ConsumerStatefulWidget {
  const CategoryScreen({super.key});

  @override
  ConsumerState<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends ConsumerState<CategoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _minPriceController = TextEditingController();
  final TextEditingController _maxPriceController = TextEditingController();

  bool _isOverlayOpen = false;
  bool _isFilterTab = false;
  String _searchQuery = '';

  RangeValues _priceRangeValues = const RangeValues(0, 150000);
  int? _selectedRating;
  final Set<String> _selectedBrands = {};
  final Set<String> _selectedCategories = {};

  @override
  void dispose() {
    _searchController.dispose();
    _minPriceController.dispose();
    _maxPriceController.dispose();
    super.dispose();
  }

  void _resetFilters() {
    setState(() {
      _searchController.clear();
      _minPriceController.clear();
      _maxPriceController.clear();
      _searchQuery = '';
      _isFilterTab = false;
      _selectedRootId = null;
      _priceRangeValues = const RangeValues(0, 150000);
      _selectedRating = null;
      _selectedBrands.clear();
      _selectedCategories.clear();
    });
  }

  String? _selectedRootId;

  List<Category> _rootCategories(List<Category> categories) {
    final roots = categories
        .where(
          (category) => category.parentId == null || category.parentId!.isEmpty,
        )
        .toList();
    return roots.isNotEmpty ? roots : categories;
  }

  List<Category> _childrenOf(Category category, List<Category> categories) {
    if (category.children.isNotEmpty) return category.children;
    return categories.where((child) => child.parentId == category.id).toList();
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final brandsAsync = ref.watch(brandsProvider);
    final allProductsAsync = ref.watch(allProductsProvider);
    final categories = categoriesAsync.value ?? const <Category>[];
    final roots = _rootCategories(categories);

    final mediaTopPadding = MediaQuery.of(context).padding.top;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

    final double availableOverlayHeight =
        (MediaQuery.of(context).size.height -
                mediaTopPadding -
                110 -
                keyboardHeight)
            .clamp(120.0, MediaQuery.of(context).size.height * 0.70);

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: AppColors.creamBackground,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.darkText),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
        title: const Text(
          'Categories',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: AppColors.darkText,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Filter categories',
            icon: const Icon(Icons.tune_rounded, color: AppColors.darkText),
            onPressed: () {
              setState(() {
                _isOverlayOpen = true;
                _isFilterTab = true;
              });
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              const SizedBox(height: 4),
              HomeSearchBar(
                controller: _searchController,
                hintText: 'Search categories...',
                onChanged: (val) {
                  setState(() {
                    _searchQuery = val.trim().toLowerCase();
                  });
                },
                onFilterTap: () {
                  setState(() {
                    _isOverlayOpen = true;
                    _isFilterTab = true;
                  });
                },
              ),
              const SizedBox(height: 12),
              _buildCategoryChips(roots),
              const SizedBox(height: 8),
              Expanded(
                child: categoriesAsync.when(
                  data: _buildCategoryBrowser,
                  loading: () => const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primaryOrange,
                    ),
                  ),
                  error: (err, stack) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Could not load categories: $err',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.errorRed),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          if (_isOverlayOpen)
            Positioned(
              top: 56,
              left: 0,
              right: 0,
              bottom: 0,
              child: Stack(
                children: [
                  GestureDetector(
                    onTap: () => setState(() => _isOverlayOpen = false),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.28),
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
                          onClose: () => setState(() => _isOverlayOpen = false),
                          onSelectCategory: (catName) {
                            setState(() {
                              _searchQuery = catName.toLowerCase();
                              _isOverlayOpen = false;
                            });
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCategoryChips(List<Category> roots) {
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          _buildCategoryChip(
            label: 'All',
            selected: _selectedRootId == null,
            onTap: () => setState(() => _selectedRootId = null),
          ),
          ...roots.map(
            (category) => _buildCategoryChip(
              label: category.name,
              selected: _selectedRootId == category.id,
              onTap: () => setState(() => _selectedRootId = category.id),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        backgroundColor: AppColors.white,
        selectedColor: AppColors.primaryOrange,
        side: BorderSide(
          color: selected ? AppColors.primaryOrange : AppColors.border,
        ),
        labelStyle: TextStyle(
          color: selected ? Colors.white : AppColors.darkText,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  Widget _buildCategoryBrowser(List<Category> categories) {
    final roots = _rootCategories(categories);
    final query = _searchQuery;
    final visibleRoots = roots.where((root) {
      if (query.isEmpty || root.name.toLowerCase().contains(query)) return true;
      return _childrenOf(
        root,
        categories,
      ).any((child) => child.name.toLowerCase().contains(query));
    }).toList();

    if (visibleRoots.isEmpty) {
      return Center(
        child: Text(
          query.isEmpty ? 'No categories available' : 'No categories found',
          style: const TextStyle(color: AppColors.secondaryText),
        ),
      );
    }

    final selectedRoot = visibleRoots.firstWhere(
      (root) => root.id == _selectedRootId,
      orElse: () => visibleRoots.first,
    );
    final subcategories = _childrenOf(selectedRoot, categories);
    final visibleSubcategories =
        query.isEmpty || selectedRoot.name.toLowerCase().contains(query)
        ? subcategories
        : subcategories
              .where((category) => category.name.toLowerCase().contains(query))
              .toList();
    final displayCategories =
        visibleSubcategories.isEmpty && subcategories.isEmpty
        ? [selectedRoot]
        : visibleSubcategories;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 126,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: Color(0xFFFFFBF7),
              border: Border(right: BorderSide(color: AppColors.border)),
            ),
            child: Scrollbar(
              thumbVisibility: true,
              child: ListView.separated(
                padding: const EdgeInsets.only(bottom: 100),
                itemCount: visibleRoots.length,
                separatorBuilder: (context, index) =>
                    const Divider(height: 1, color: AppColors.border),
                itemBuilder: (context, index) {
                  final category = visibleRoots[index];
                  return _buildRootCategoryTile(
                    category,
                    isSelected: category.id == selectedRoot.id,
                    onTap: () => setState(() => _selectedRootId = category.id),
                  );
                },
              ),
            ),
          ),
        ),
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          selectedRoot.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.darkText,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        selectedRoot.productsCount > 0
                            ? '${selectedRoot.productsCount} items'
                            : '${displayCategories.length} categories',
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 100),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 9,
                    mainAxisSpacing: 9,
                    childAspectRatio: 0.76,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) =>
                        _buildSubcategoryTile(displayCategories[index]),
                    childCount: displayCategories.length,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRootCategoryTile(
    Category category, {
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isSelected ? const Color(0xFFFFF0E4) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: isSelected
                    ? AppColors.primaryOrange
                    : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: 34,
                  height: 34,
                  child: _buildCategoryImage(
                    category.image,
                    iconSize: 18,
                    fallbackIcon: category.icon,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  category.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubcategoryTile(Category category) {
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(
          '/categories/${category.id}?name=${Uri.encodeComponent(category.name)}',
        ),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Color(0x08000000),
                blurRadius: 7,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox.expand(
                      child: _buildCategoryImage(
                        category.image,
                        iconSize: 34,
                        fallbackIcon: category.icon,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(9, 0, 9, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      category.productsCount > 0
                          ? '${category.productsCount} items'
                          : 'Browse products',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryImage(
    String? rawImage, {
    required double iconSize,
    String? fallbackIcon,
  }) {
    final imageUrl = ApiClient.apiImage(rawImage);
    if (imageUrl.isEmpty) {
      return Container(
        color: AppColors.paleOrange,
        alignment: Alignment.center,
        child: _categoryFallbackIcon(fallbackIcon, iconSize),
      );
    }

    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: BoxFit.cover,
      placeholder: (context, url) => Container(
        color: AppColors.paleOrange,
        alignment: Alignment.center,
        child: Icon(
          Icons.category_outlined,
          size: iconSize,
          color: AppColors.primaryOrange.withValues(alpha: 0.7),
        ),
      ),
      errorWidget: (context, url, error) => Container(
        color: AppColors.paleOrange,
        alignment: Alignment.center,
        child: _categoryFallbackIcon(fallbackIcon, iconSize),
      ),
    );
  }

  Widget _categoryFallbackIcon(String? icon, double size) {
    if (icon != null && icon.trim().isNotEmpty) {
      return Text(icon, style: TextStyle(fontSize: size));
    }
    return Icon(
      Icons.category_outlined,
      size: size,
      color: AppColors.primaryOrange,
    );
  }
}
