import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../models/product.dart';

class CategoryItem {
  final String id;
  final String name;
  final String imageUrl;

  const CategoryItem({
    required this.id,
    required this.name,
    required this.imageUrl,
  });
}

class CategoryCarousel extends StatelessWidget {
  final List<Category>? apiCategories;

  const CategoryCarousel({
    super.key,
    this.apiCategories,
  });

  static const List<CategoryItem> defaultCategories = [
    CategoryItem(
      id: 'handicrafts-gifts',
      name: 'Handicrafts\n& Gifts',
      imageUrl:
          'https://images.unsplash.com/photo-1513519245088-0e12902e5a38?w=300',
    ),
    CategoryItem(
      id: 'traditional-handicrafts',
      name: 'Traditional\nHandicrafts',
      imageUrl:
          'https://images.unsplash.com/photo-1544816155-12df9643f363?w=300',
    ),
    CategoryItem(
      id: 'groceries',
      name: 'Groceries',
      imageUrl:
          'https://images.unsplash.com/photo-1610832958506-aa56368176cf?w=300',
    ),
    CategoryItem(
      id: 'mens-clothing',
      name: "Men's\nClothing",
      imageUrl:
          'https://images.unsplash.com/photo-1542291026-7eec264c27ff?w=300',
    ),
    CategoryItem(
      id: 'local-art',
      name: 'Local Art',
      imageUrl:
          'https://images.unsplash.com/photo-1555041469-a586c61ea9bc?w=300',
    ),
    CategoryItem(
      id: 'beauty-care',
      name: 'Beauty &\nCare',
      imageUrl:
          'https://images.unsplash.com/photo-1522337360788-8b13dee7a37e?w=300',
    ),
  ];

  static String getFallbackImageUrl(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('handicraft') || lower.contains('craft') || lower.contains('gift')) {
      return 'https://images.unsplash.com/photo-1513519245088-0e12902e5a38?w=300';
    } else if (lower.contains('food') || lower.contains('grocery') || lower.contains('groceries') || lower.contains('drink')) {
      return 'https://images.unsplash.com/photo-1610832958506-aa56368176cf?w=300';
    } else if (lower.contains('apparel') || lower.contains('fashion') || lower.contains('cloth') || lower.contains('men')) {
      return 'https://images.unsplash.com/photo-1542291026-7eec264c27ff?w=300';
    } else if (lower.contains('home') || lower.contains('living') || lower.contains('art') || lower.contains('decor')) {
      return 'https://images.unsplash.com/photo-1555041469-a586c61ea9bc?w=300';
    } else if (lower.contains('electronic') || lower.contains('tech') || lower.contains('gadget')) {
      return 'https://images.unsplash.com/photo-1505740420928-5e560c06d30e?w=300';
    } else if (lower.contains('beauty') || lower.contains('health') || lower.contains('care') || lower.contains('cosmetic')) {
      return 'https://images.unsplash.com/photo-1522337360788-8b13dee7a37e?w=300';
    }
    return 'https://images.unsplash.com/photo-1544816155-12df9643f363?w=300';
  }

  @override
  Widget build(BuildContext context) {
    final List<CategoryItem> items = (apiCategories != null && apiCategories!.isNotEmpty)
        ? apiCategories!.map((c) {
            final img = ApiClient.apiImage(c.image);
            return CategoryItem(
              id: c.id,
              name: c.name,
              imageUrl: img.isNotEmpty ? img : getFallbackImageUrl(c.name),
            );
          }).toList()
        : defaultCategories;

    return SizedBox(
      height: 104,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final cat = items[index];
          return GestureDetector(
            onTap: () {
              context.push('/categories/${cat.id}?name=${Uri.encodeComponent(cat.name)}');
            },
            child: Container(
              width: 76,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Circular Image Container with Subtle Double Border Ring
                  Container(
                    width: 58,
                    height: 58,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.white,
                      border: Border.all(
                        color: AppColors.border.withValues(alpha: 0.8),
                        width: 1.5,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0A000000),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Container(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.paleOrange,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.network(
                        cat.imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Image.network(
                          getFallbackImageUrl(cat.name),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => const Icon(
                            Icons.shopping_bag_outlined,
                            color: AppColors.primaryOrange,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Label underneath
                  Expanded(
                    child: Text(
                      cat.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkText,
                        height: 1.15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
