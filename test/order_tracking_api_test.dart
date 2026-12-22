import 'package:flutter_test/flutter_test.dart';

import 'package:gosika_ecommerce_app/models/order.dart';

void main() {
  group('OrderTracking.fromJson', () {
    test('maps the Laravel delivery tracking resource fields', () {
      final tracking = OrderTracking.fromJson({
        'status': 'out_for_delivery',
        'title': 'Out for delivery',
        'description': 'Your package is on its way to your delivery address.',
        'location_zone': 'Kathmandu, Nepal',
        'latitude': 27.7172,
        'longitude': 85.3240,
        'note': null,
        'tracked_at': '2026-12-22T05:45:00.000000Z',
        'created_at': '2026-12-22T05:45:00.000000Z',
      });

      expect(tracking.status, 'out_for_delivery');
      expect(tracking.title, 'Out for delivery');
      expect(
        tracking.description,
        'Your package is on its way to your delivery address.',
      );
      expect(tracking.locationZone, 'Kathmandu, Nepal');
      expect(tracking.latitude, 27.7172);
      expect(tracking.longitude, 85.3240);
      expect(tracking.note, isEmpty);
      expect(tracking.trackedAt, DateTime.parse('2026-12-22T05:45:00.000000Z'));
    });

    test('uses created_at when tracked_at is absent', () {
      final tracking = OrderTracking.fromJson({
        'status': 'picked_up',
        'created_at': '2026-12-22T05:45:00.000000Z',
      });

      expect(tracking.trackedAt, DateTime.parse('2026-12-22T05:45:00.000000Z'));
    });
  });

  test('VendorOrder reads the assigned delivery partner resource', () {
    final vendorOrder = VendorOrder.fromJson({
      'id': 'vendor-order-id',
      'vendor_order_number': 'VO-1001',
      'status': 'out_for_delivery',
      'delivery_status': 'out_for_delivery',
      'grand_total': '2499.00',
      'items': [],
      'assignment': {
        'delivery_partner_name': 'Ramesh Thapa',
        'delivery_partner': {
          'name': 'Ramesh Thapa',
          'phone': '9801234567',
          'vehicle_type': 'Bike',
          'vehicle_number': 'BA 2 PA 4321',
        },
      },
    });

    expect(vendorOrder.deliveryPartner?.name, 'Ramesh Thapa');
    expect(vendorOrder.deliveryPartner?.phone, '9801234567');
    expect(vendorOrder.deliveryPartner?.vehicleType, 'Bike');
    expect(vendorOrder.deliveryPartner?.vehicleNumber, 'BA 2 PA 4321');
  });
}
