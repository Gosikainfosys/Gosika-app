import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart' as p;
import '../core/theme/app_colors.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';

class CartIconBadge extends ConsumerWidget {
  final VoidCallback? onTap;
  final GlobalKey? iconKey;
  final Color iconColor;
  final double size;

  const CartIconBadge({
    super.key,
    this.onTap,
    this.iconKey,
    this.iconColor = AppColors.darkText,
    this.size = 22.0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAuthenticated = ref.watch(authProvider).isAuthenticated;

    return GestureDetector(
      key: iconKey,
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: p.Consumer<CartProvider>(
        builder: (ctx, cart, _) {
          final showBadge = isAuthenticated && cart.itemCount > 0;
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.shopping_cart_outlined,
                color: iconColor,
                size: size,
              ),
              if (showBadge)
                Positioned(
                  right: -6,
                  top: -6,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF97316),
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      '${cart.itemCount}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
