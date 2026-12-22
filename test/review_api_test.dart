import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/models/review.dart';

void main() {
  test('CustomerReview parses the Laravel customer review resource', () {
    final review = CustomerReview.fromJson({
      'id': 'review-uuid',
      'rating': 4,
      'title': 'Good quality',
      'body': 'The product matches the description.',
      'photos': ['https://cdn.example.test/reviews/photo.jpg'],
      'status': 'pending',
      'reply': 'Thank you for your feedback.',
      'order_item_id': 'order-item-uuid',
      'product_id': 'product-uuid',
      'product_name': 'Bluetooth Headphones',
      'image': 'https://cdn.example.test/products/headphones.jpg',
      'created_at': '2026-12-22T05:45:00.000000Z',
    });

    expect(review.id, 'review-uuid');
    expect(review.rating, 4);
    expect(review.title, 'Good quality');
    expect(review.body, 'The product matches the description.');
    expect(review.photos, ['https://cdn.example.test/reviews/photo.jpg']);
    expect(review.status, 'pending');
    expect(review.reply, 'Thank you for your feedback.');
    expect(review.orderItemId, 'order-item-uuid');
    expect(review.productId, 'product-uuid');
    expect(review.productName, 'Bluetooth Headphones');
    expect(review.image, 'https://cdn.example.test/products/headphones.jpg');
    expect(review.createdAt, DateTime.parse('2026-12-22T05:45:00.000000Z'));
  });

  test('PendingReviewItem parses the Laravel eligible order item resource', () {
    final item = PendingReviewItem.fromJson({
      'id': 'order-item-uuid',
      'product_id': 'product-uuid',
      'product_name': 'Bluetooth Headphones',
      'image': 'https://cdn.example.test/products/headphones.jpg',
      'quantity': 2,
      'unit_price': '2499.50',
      'delivery_status': 'delivered',
      'order_id': 'order-uuid',
      'order_number': 'ORD-2026-1001',
      'placed_at': '2026-12-20T08:00:00.000000Z',
    });

    expect(item.id, 'order-item-uuid');
    expect(item.productId, 'product-uuid');
    expect(item.productName, 'Bluetooth Headphones');
    expect(item.image, 'https://cdn.example.test/products/headphones.jpg');
    expect(item.quantity, 2);
    expect(item.unitPrice, 2499.5);
    expect(item.deliveryStatus, 'delivered');
    expect(item.orderId, 'order-uuid');
    expect(item.orderNumber, 'ORD-2026-1001');
    expect(item.placedAt, DateTime.parse('2026-12-20T08:00:00.000000Z'));
  });
}
