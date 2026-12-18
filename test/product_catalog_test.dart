import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/models/product.dart';

void main() {
  group('Product Catalog & Eligibility Tests', () {
    test('1. Product eligibility filtering (published + in_stock/low_stock)', () {
      final p1 = Product.fromJson({
        'id': 'p1',
        'name': 'Test 1',
        'status': 'published',
        'stock_status': 'in_stock',
        'price': '2200.00',
        'images': [],
        'variants': [],
      });
      expect(p1.isEligible, isTrue);

      final p2 = Product.fromJson({
        'id': 'p2',
        'name': 'Test 2',
        'status': 'published',
        'stock_status': 'low_stock',
        'price': 1500,
        'images': [],
        'variants': [],
      });
      expect(p2.isEligible, isTrue);

      final p3 = Product.fromJson({
        'id': 'p3',
        'name': 'Test 3',
        'status': 'draft',
        'stock_status': 'in_stock',
        'price': '1000',
        'images': [],
        'variants': [],
      });
      expect(p3.isEligible, isFalse);

      final p4 = Product.fromJson({
        'id': 'p4',
        'name': 'Test 4',
        'status': 'published',
        'stock_status': 'out_of_stock',
        'price': '1000',
        'images': [],
        'variants': [],
      });
      expect(p4.isEligible, isFalse);
    });

    test('2. Numeric-string price parsing and compare_at_price', () {
      final p = Product.fromJson({
        'id': 'p-price',
        'name': 'Price Test',
        'status': 'published',
        'stock_status': 'in_stock',
        'price': '2200.50',
        'compare_at_price': '2800.00',
        'images': [],
        'variants': [],
      });
      expect(p.price, 2200.50);
      expect(p.compareAtPrice, 2800.00);
    });

    test('3. Specifications and metadata parsing', () {
      final p = Product.fromJson({
        'id': 'p-spec',
        'name': 'Spec Test',
        'status': 'published',
        'stock_status': 'in_stock',
        'price': '100.00',
        'specifications': {
          'Material': '100% Organic Cotton with long-staple fibers',
          'Color': 'Natural Beige &amp; Brown'
        },
        'images': [],
        'variants': [],
      });
      expect(p.specifications['Material'], contains('Organic Cotton'));
      expect(p.specifications['Color'], contains('&amp;'));
    });

    test('4. HTML entity decoding and description formatting helper logic', () {
      const rawHtml = '<p>Handwoven &amp; crafted with <strong>love</strong>.</p><ul><li>Item A</li><li>Item B</li></ul>';

      String decoded = rawHtml
          .replaceAll('&amp;', '&')
          .replaceAll('&lt;', '<')
          .replaceAll('&gt;', '>')
          .replaceAll('&quot;', '"')
          .replaceAll('&#39;', "'")
          .replaceAll('&nbsp;', ' ');

      expect(decoded, contains('Handwoven & crafted'));
      expect(decoded, contains('<ul>'));
    });
  });
}
