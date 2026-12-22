import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/core/constants.dart';
import 'package:gosika_ecommerce_app/models/product.dart';

void main() {
  group('Product Catalog & Eligibility Tests', () {
    test('1. Product eligibility filtering (published + in_stock/low_stock only)', () {
      final p1 = Product.fromJson({
        'id': '341cb5ce-68b9-4a3f-bde4-25e4782d9291',
        'name': 'Lenovo V15 Gen 5 IRL Laptop',
        'status': 'published',
        'stock_status': 'low_stock',
        'price': '106000.00',
        'compare_at_price': '120000.00',
        'images': [],
      });
      expect(p1.isEligible, isTrue);

      final p2 = Product.fromJson({
        'id': 'p2',
        'name': 'In Stock Published',
        'status': 'published',
        'stock_status': 'in_stock',
        'price': 1500,
        'images': [],
      });
      expect(p2.isEligible, isTrue);

      // Draft status
      final p3 = Product.fromJson({
        'id': 'p3',
        'name': 'Draft Product',
        'status': 'draft',
        'stock_status': 'in_stock',
        'price': '1000',
      });
      expect(p3.isEligible, isFalse);

      // Active status (not 'published')
      final p3b = Product.fromJson({
        'id': 'p3b',
        'name': 'Active Product',
        'status': 'active',
        'stock_status': 'in_stock',
        'price': '1000',
      });
      expect(p3b.isEligible, isFalse);

      // Out of stock
      final p4 = Product.fromJson({
        'id': 'p4',
        'name': 'Out of Stock Product',
        'status': 'published',
        'stock_status': 'out_of_stock',
        'price': '1000',
      });
      expect(p4.isEligible, isFalse);

      // Missing status & missing stock status
      final p5 = Product.fromJson({
        'id': 'p5',
        'name': 'Missing fields',
        'price': '1000',
      });
      expect(p5.isEligible, isFalse);
    });

    test('2. Response envelope parsing (data array vs data.data paginated resource)', () {
      // Data as array
      final listEnvelope = {
        'success': true,
        'data': [
          {
            'id': '341cb5ce-68b9-4a3f-bde4-25e4782d9291',
            'name': 'Lenovo V15',
            'status': 'published',
            'stock_status': 'low_stock',
            'price': '106000.00',
          }
        ],
        'meta': {'current_page': 1, 'last_page': 1, 'total': 1}
      };

      final listData = listEnvelope['data'] as List;
      final parsedList = listData.map((e) => Product.fromJson(e as Map<String, dynamic>)).where((p) => p.isEligible).toList();
      expect(parsedList.length, 1);
      expect(parsedList.first.id, '341cb5ce-68b9-4a3f-bde4-25e4782d9291');

      // Data as Map containing paginated data.data
      final paginatedEnvelope = {
        'success': true,
        'data': {
          'data': [
            {
              'id': '341cb5ce-68b9-4a3f-bde4-25e4782d9291',
              'name': 'Lenovo V15',
              'status': 'published',
              'stock_status': 'in_stock',
              'price': '106000.00',
            }
          ],
          'current_page': 1,
          'last_page': 5,
          'per_page': 20,
          'total': 100,
        }
      };

      final rawDataMap = paginatedEnvelope['data'] as Map<String, dynamic>;
      final rawInnerList = rawDataMap['data'] as List;
      final parsedPaginated = rawInnerList.map((e) => Product.fromJson(e as Map<String, dynamic>)).where((p) => p.isEligible).toList();
      expect(parsedPaginated.length, 1);

      final meta = PaginationMeta.fromJson(rawDataMap);
      expect(meta.currentPage, 1);
      expect(meta.lastPage, 5);
      expect(meta.total, 100);
    });

    test('3. Image URL resolution and preservation of absolute admin URLs', () {
      final json = {
        'id': '341cb5ce-68b9-4a3f-bde4-25e4782d9291',
        'name': 'Lenovo V15',
        'status': 'published',
        'stock_status': 'low_stock',
        'price': '106000.00',
        'primary_image': {
          'url': 'https://admin.itti.com.np/storage/product/lenovo-v15-gen-5-irl-core-5-210h-price-nepal/thumb/d4eef542-b209-40b8-82ce-7fe363de5c23.webp'
        },
        'images': [
          {
            'url': 'https://admin.itti.com.np/storage/product/lenovo-v15-gen-5-irl-core-5-210h-price-nepal/thumb/d4eef542-b209-40b8-82ce-7fe363de5c23.webp'
          },
          {
            'url': 'product/lenovo-v15-2.webp'
          }
        ]
      };

      final p = Product.fromJson(json);
      expect(p.image, startsWith('https://admin.itti.com.np/storage/product/lenovo-v15'));
      expect(p.images.length, 2);
      expect(p.images[0], startsWith('https://admin.itti.com.np/storage/product/lenovo-v15'));
      expect(p.images[1], equals('https://gosika.sital.info.np/storage/product/lenovo-v15-2.webp'));
    });

    test('Category parses hierarchy and product counts from API data', () {
      final parent = Category.fromJson({
        'id': 'parent-id',
        'name': 'Handicrafts',
        'slug': 'handicrafts',
        'products_count': '142',
        'children': [
          {
            'id': 'child-id',
            'parent_id': 'parent-id',
            'name': 'Wood Carvings',
            'slug': 'wood-carvings',
            'products_count': 24,
          },
        ],
      });

      expect(parent.parentId, isNull);
      expect(parent.productsCount, 142);
      expect(parent.children, hasLength(1));
      expect(parent.children.single.parentId, 'parent-id');
      expect(parent.children.single.productsCount, 24);
    });

    test('4. Price formatting helper logic for valid and missing/invalid values', () {
      expect(formatNPR('106000.00'), contains('106,000.00'));
      expect(formatNPR(120000), contains('120,000.00'));

      expect(formatNPR(null), isEmpty);
      expect(formatNPR('0'), isEmpty);
      expect(formatNPR('invalid'), isEmpty);
      expect(formatNPR(-100), isEmpty);
    });
  });
}
