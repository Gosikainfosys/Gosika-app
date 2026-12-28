import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/models/notification_model.dart';
import 'package:gosika_ecommerce_app/screens/message/notification_card.dart';
import 'package:gosika_ecommerce_app/screens/message/notification_presentation.dart';

void main() {
  test('reads Laravel notification category as the notification type', () {
    final notification = NotificationItem.fromJson({
      'id': 'notification-1',
      'category': 'delivery',
      'title': 'Your order is out for delivery',
      'message': 'Your order is on its way.',
    });

    expect(notification.type, 'delivery');
    expect(
      NotificationPresentation.fromNotification(notification).label,
      'Delivery',
    );
  });

  test('parses Laravel notification response envelope and unread metadata', () {
    final response = NotificationResponse.fromJson({
      'success': true,
      'message': 'Notifications retrieved.',
      'data': [
        {
          'id': 'notification-1',
          'category': 'delivery',
          'title': 'Delivery update',
          'message': 'Your order is on its way.',
        },
      ],
      'meta': {'unread_count': 27},
    });

    expect(response.notifications, hasLength(1));
    expect(response.notifications.single.type, 'delivery');
    expect(response.unreadCount, 27);
  });

  test('parses nested Laravel paginated notification data', () {
    final response = NotificationResponse.fromJson({
      'data': {
        'data': [
          {
            'id': 'notification-1',
            'category': 'order',
            'title': 'Order update',
            'message': 'Your order was confirmed.',
          },
        ],
        'meta': {'unread_count': 3},
      },
    });

    expect(response.notifications, hasLength(1));
    expect(response.unreadCount, 3);
  });

  test('notification categories use distinct presentation styles', () {
    final types = [
      'order',
      'delivery',
      'payment',
      'return',
      'promotion',
      'announcement',
      'service',
      'maintenance',
      'security',
    ];
    final presentations = types.map((type) {
      return NotificationPresentation.fromNotification(
        NotificationItem.fromJson({
          'id': type,
          'category': type,
          'title': 'Update',
          'message': 'Update',
        }),
      );
    }).toList();

    expect(
      presentations.map((style) => style.label).toSet(),
      hasLength(types.length),
    );
    expect(
      presentations.map((style) => style.color).toSet(),
      hasLength(types.length),
    );
  });

  testWidgets('notification card renders without decoration errors', (
    tester,
  ) async {
    final notification = NotificationItem(
      id: 'notification-1',
      type: 'delivery',
      title: 'Delivery update',
      message: 'Your order is on its way.',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NotificationCard(
            notification: notification,
            isUnread: true,
            timeText: 'Just now',
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Delivery update'), findsOneWidget);
    expect(find.text('Your order is on its way.'), findsOneWidget);
  });
}
