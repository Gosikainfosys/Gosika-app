import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/core/push_notification_route.dart';

void main() {
  group('pushNotificationRoute', () {
    test('opens the existing conversation route for chat pushes', () {
      expect(
        pushNotificationRoute({
          'type': 'chat_message',
          'conversation_id': 'conversation-123',
        }),
        '/messages/conversations/conversation-123',
      );
    });

    test('opens the existing order details route for order pushes', () {
      expect(
        pushNotificationRoute({
          'type': 'order_status',
          'screen': 'order_details',
          'order_id': 'order-123',
        }),
        '/orders/order-123',
      );
    });

    test('falls back to the notification center for incomplete payloads', () {
      expect(pushNotificationRoute({'type': 'chat_message'}), '/messages');
      expect(pushNotificationRoute(const {}), '/notifications');
    });
  });
}
