import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/providers/cart_provider.dart';
import 'package:gosika_ecommerce_app/screens/home/widgets/modern_product_card.dart';
import 'package:gosika_ecommerce_app/shared/widgets/gosika_logo.dart';
import 'package:gosika_ecommerce_app/shared/widgets/primary_auth_button.dart';
import 'package:provider/provider.dart' as p;

void main() {
  testWidgets('GosikaLogo renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GosikaLogo(logoSize: 80, showTagline: true),
        ),
      ),
    );

    expect(find.text('GOSIKA'), findsOneWidget);
    expect(find.text('Shop Smarter, Live Better'), findsOneWidget);
  });

  testWidgets('PrimaryAuthButton renders and responds to tap', (WidgetTester tester) async {
    bool tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PrimaryAuthButton(
            text: 'Create Account',
            onPressed: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Create Account'), findsOneWidget);
    await tester.tap(find.text('Create Account'));
    expect(tapped, isTrue);
  });

  testWidgets('ModernProductCard fits carousel and grid constraints', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cartProvider = _TestCartProvider();
    addTearDown(cartProvider.dispose);

    const product = ModernProductData(
      id: 'product-1',
      title: 'Demo Product',
      subtitle: 'Everest Textiles',
      imageUrl: 'https://example.com/product.png',
      currentPrice: 'Rs. 800.00',
      oldPrice: 'Rs. 1,000.00',
      discountBadge: '-20%',
    );

    await tester.pumpWidget(
      ProviderScope(
        child: p.ChangeNotifierProvider<CartProvider>.value(
          value: cartProvider,
          child: MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  SizedBox(
                    height: 256,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: const [
                        ModernProductCard(product: product),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: GridView.count(
                        crossAxisCount: 2,
                        childAspectRatio: 0.68,
                        crossAxisSpacing: 8,
                        children: const [
                          ModernProductCard(product: product),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

class _TestCartProvider extends CartProvider {
  @override
  Future<void> fetchCart() async {}
}
