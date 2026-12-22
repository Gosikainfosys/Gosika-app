import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/models/order.dart';
import 'package:gosika_ecommerce_app/models/return_model.dart';

void main() {
  group('ReturnRequest.fromJson', () {
    test('maps Laravel return detail fields and nested history/media', () {
      final request = ReturnRequest.fromJson({
        'id': 'return-uuid',
        'return_number': 'RET-1024',
        'request_type': 'return_refund',
        'request_type_label': 'Return & Refund',
        'reason_type': 'damaged',
        'reason': 'The item arrived damaged.',
        'quantity': 2,
        'refund_amount': '3499.50',
        'preferred_resolution': 'refund',
        'status': 'refund_pending',
        'status_label': 'Refund Pending',
        'response': 'Refund approved by the store.',
        'window_expires_at': '2026-12-30T00:00:00.000000Z',
        'return_method': 'pickup',
        'pickup_instructions': 'Keep the item packed.',
        'inspection_condition': 'damaged',
        'inspection_condition_label': 'Damaged',
        'inspection_notes': 'Screen is cracked.',
        'inspected_at': '2026-12-22T05:45:00.000000Z',
        'exchange_dispatched_at': null,
        'replacement_dispatched_at': null,
        'closed_at': null,
        'product_name': 'Bluetooth Headphones',
        'product_image': 'https://cdn.example.test/headphones.jpg',
        'order_id': 'order-uuid',
        'order_number': 'ORD-2026-1001',
        'media': [
          {
            'id': 'media-uuid',
            'type': 'photo',
            'url': 'https://cdn.example.test/return-photo.jpg',
            'mime_type': 'image/jpeg',
            'original_name': 'damage.jpg',
            'size': 2048,
          },
        ],
        'status_history': [
          {
            'from': 'inspected',
            'to': 'refund_pending',
            'notes': 'Refund is being processed.',
            'changed_by': 'Store support',
            'at': '2026-12-23T09:30:00.000000Z',
          },
        ],
        'created_at': '2026-12-20T08:00:00.000000Z',
        'reviewed_at': '2026-12-21T08:00:00.000000Z',
      });

      expect(request.id, 'return-uuid');
      expect(request.returnNumber, 'RET-1024');
      expect(request.formattedRequestTypeLabel, 'Return & Refund');
      expect(request.formattedStatusLabel, 'Refund Pending');
      expect(request.refundAmount, 3499.5);
      expect(request.returnMethod, 'pickup');
      expect(request.inspectionConditionLabel, 'Damaged');
      expect(request.productImage, 'https://cdn.example.test/headphones.jpg');
      expect(request.media, hasLength(1));
      expect(request.media.single.originalName, 'damage.jpg');
      expect(
        request.media.single.url,
        'https://cdn.example.test/return-photo.jpg',
      );
      expect(request.statusHistory, hasLength(1));
      expect(request.statusHistory.single.from, 'inspected');
      expect(request.statusHistory.single.to, 'refund_pending');
      expect(request.statusHistory.single.changedBy, 'Store support');
    });

    test(
      'handles optional API fields without manufacturing timeline events',
      () {
        final request = ReturnRequest.fromJson({
          'id': 'return-uuid',
          'return_number': 'RET-1025',
          'status': 'requested',
        });

        expect(request.status, 'requested');
        expect(request.formattedStatusLabel, 'Requested');
        expect(request.media, isEmpty);
        expect(request.statusHistory, isEmpty);
        expect(request.windowExpiresAt, isNull);
      },
    );
  });

  test('uses Laravel order and item eligibility flags for return choices', () {
    final order = Order.fromJson({
      'id': 'order-uuid',
      'order_number': 'ORD-2026-1001',
      'status': 'delivered',
      'can_request_return': true,
      'return_window_expires_at': '2026-12-30T00:00:00.000000Z',
      'items': [
        {
          'id': 'eligible-item',
          'product_name': 'Delivered product',
          'quantity': 2,
          'delivery_status': 'delivered',
          'can_request_return': true,
        },
        {
          'id': 'ineligible-item',
          'product_name': 'Already requested product',
          'quantity': 1,
          'delivery_status': 'delivered',
          'can_request_return': false,
        },
      ],
    });

    expect(order.canRequestReturn, isTrue);
    expect(order.returnEligibleItems.map((item) => item.id), ['eligible-item']);
    expect(
      order.returnWindowExpiresAt,
      DateTime.parse('2026-12-30T00:00:00.000000Z'),
    );
  });
}
