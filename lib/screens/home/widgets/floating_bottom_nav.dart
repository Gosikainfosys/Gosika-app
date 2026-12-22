import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../widgets/cart_icon_badge.dart';

class FloatingBottomNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemTapped;
  final GlobalKey? cartIconKey;

  const FloatingBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onItemTapped,
    this.cartIconKey,
  });

  @override
  Widget build(BuildContext context) {
    final navItems = [
      {
        'label': 'Home',
        'icon': Icons.home_outlined,
        'activeIcon': Icons.home_rounded,
      },
      {
        'label': 'Categories',
        'icon': Icons.grid_view_outlined,
        'activeIcon': Icons.grid_view_rounded,
      },
      {
        'label': 'Cart',
        'icon': Icons.shopping_bag_outlined,
        'activeIcon': Icons.shopping_bag_rounded,
      },
      {
        'label': 'Messages',
        'icon': Icons.message_outlined,
        'activeIcon': Icons.message_rounded,
      },
      {
        'label': 'Account',
        'icon': Icons.person_outline_rounded,
        'activeIcon': Icons.person_rounded,
      },
    ];

    return Container(
      height: 80,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x18000000),
              blurRadius: 16,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final totalWidth = constraints.maxWidth;
            final itemWidth = totalWidth / navItems.length;
            final indicatorWidth = itemWidth - 6.0;
            const indicatorHeight = 50.0;
            final leftPosition = selectedIndex * itemWidth + 3.0;

            return Stack(
              alignment: Alignment.centerLeft,
              children: [
                // Solid Rectangular Active Indicator Button (Without Gradient)
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  left: leftPosition,
                  top: (64 - indicatorHeight) / 2,
                  child: Container(
                    width: indicatorWidth,
                    height: indicatorHeight,
                    decoration: BoxDecoration(
                      color: AppColors.primaryOrange, // Solid Vibrant Orange
                      borderRadius: BorderRadius.circular(
                        12,
                      ), // Rectangular Button
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x25FF5A00),
                          blurRadius: 8,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                  ),
                ),

                // Navigation Items Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: List.generate(navItems.length, (index) {
                    final item = navItems[index];
                    final isSelected = selectedIndex == index;
                    final isCart = index == 2;

                    return Expanded(
                      child: GestureDetector(
                        onTap: () => onItemTapped(index),
                        behavior: HitTestBehavior.opaque,
                        child: SizedBox(
                          height: 64,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              isCart
                                  ? CartIconBadge(
                                      iconKey: cartIconKey,
                                      iconColor: isSelected
                                          ? Colors.white
                                          : AppColors.secondaryText,
                                      size: 20,
                                    )
                                  : Icon(
                                      isSelected
                                          ? (item['activeIcon'] as IconData)
                                          : (item['icon'] as IconData),
                                      color: isSelected
                                          ? Colors.white
                                          : AppColors.secondaryText,
                                      size: 20,
                                    ),
                              const SizedBox(height: 3),
                              Text(
                                item['label'] as String,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.bodySmall.copyWith(
                                  fontSize: 10,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
