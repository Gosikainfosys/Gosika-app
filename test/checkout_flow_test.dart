import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/models/cart_item.dart';
import 'package:gosika_ecommerce_app/models/order.dart';
import 'package:gosika_ecommerce_app/screens/checkout/order_success_screen.dart';

void main() {
  group('Checkout & Order Flow Tests', () {
    testWidgets('OrderSuccessScreen renders order number and navigation buttons', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: OrderSuccessScreen(orderNumber: 'ORD-12345'),
        ),
      );

      expect(find.text('Order Placed Successfully!'), findsOneWidget);
      expect(find.text('Your order #ORD-12345 has been received and is being processed.'), findsOneWidget);
      expect(find.text('View My Orders'), findsOneWidget);
      expect(find.text('Continue Shopping'), findsOneWidget);
    });

    testWidgets('OrderSuccessScreen renders OTP and confirmation message when deliveryOtp is provided', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: OrderSuccessScreen(
            orderNumber: 'ORD-12345',
            deliveryOtp: '891023',
          ),
        ),
      );

      expect(find.text('Order Placed Successfully!'), findsOneWidget);
      expect(find.text('Your order #ORD-12345 has been received and is being processed.'), findsOneWidget);
      expect(find.text('Delivery Confirmation OTP'), findsOneWidget);
      expect(find.text('891023'), findsOneWidget);
      expect(find.text('Please keep this OTP code safe. Share it with your delivery person upon package arrival to confirm delivery.'), findsOneWidget);
      expect(find.text('View My Orders'), findsOneWidget);
      expect(find.text('Continue Shopping'), findsOneWidget);
    });

    test('CheckoutSummary.fromJson parses valid json correctly', () {
      final json = {
        'subtotal': '1500.00',
        'discount': '100.00',
        'delivery_charge': '150.00',
        'delivery_by_store': [
          {
            'store_id': 'store-1',
            'store_name': 'Store One',
            'subtotal': '1500.00',
            'delivery_charge': '80.00',
            'is_free': false,
          },
          {
            'store_id': 'store-2',
            'store_name': 'Store Two',
            'subtotal': '2000.00',
            'delivery_charge': '0.00',
            'is_free': true,
          },
        ],
        'tax': '50.00',
        'grand_total': '1600.00',
        'coupon_code': 'SAVE10',
        'available_payment_methods': ['cod', 'esewa', 'khalti'],
        'item_count': 2,
      };

      final summary = CheckoutSummary.fromJson(json);

      expect(summary.subtotal, 1500.0);
      expect(summary.discount, 100.0);
      expect(summary.deliveryCharge, 150.0);
      expect(summary.deliveryByStore, hasLength(2));
      expect(summary.deliveryByStore[0].storeName, 'Store One');
      expect(summary.deliveryByStore[0].deliveryCharge, 80.0);
      expect(summary.deliveryByStore[0].isFree, isFalse);
      expect(summary.deliveryByStore[1].storeName, 'Store Two');
      expect(summary.deliveryByStore[1].deliveryCharge, 0.0);
      expect(summary.deliveryByStore[1].isFree, isTrue);
      expect(summary.tax, 50.0);
      expect(summary.grandTotal, 1600.0);
      expect(summary.couponCode, 'SAVE10');
      expect(summary.availablePaymentMethods, ['cod', 'esewa', 'khalti']);
      expect(summary.itemCount, 2);
    });

    test('Order.fromJson parses order details correctly', () {
      final json = {
        'id': 'uuid-ord-1',
        'order_number': 'ORD-999',
        'status': 'confirmed',
        'payment_method': 'cod',
        'payment_status': 'pending',
        'subtotal': '2000',
        'grand_total': '2000',
        'net_total': '2000',
        'items': [
          {
            'id': 'item-1',
            'product_id': 'prod-1',
            'product_name': 'Test Product',
            'quantity': 1,
            'unit_price': '2000',
            'line_total': '2000',
            'delivery_status': 'pending',
          }
        ]
      };

      final order = Order.fromJson(json);

      expect(order.id, 'uuid-ord-1');
      expect(order.orderNumber, 'ORD-999');
      expect(order.status, 'confirmed');
      expect(order.paymentMethod, 'cod');
      expect(order.grandTotal, 2000.0);
      expect(order.items.length, 1);
      expect(order.items[0].productName, 'Test Product');
    });

    test('CartItem.fromJson parses unit price and total price correctly', () {
      final json = {
        'id': 'citem-1',
        'product_id': 'prod-1',
        'name': 'Wireless Headphones',
        'unit_price': '2500.50',
        'quantity': 2,
        'total_price': '5001.00',
      };

      final item = CartItem.fromJson(json);

      expect(item.id, 'citem-1');
      expect(item.name, 'Wireless Headphones');
      expect(item.unitPrice, 2500.50);
      expect(item.quantity, 2);
      expect(item.totalPrice, 5001.00);
    });
  });
}
