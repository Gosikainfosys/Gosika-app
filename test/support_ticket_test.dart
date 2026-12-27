import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:gosika_ecommerce_app/core/api_client.dart';
import 'package:gosika_ecommerce_app/core/constants.dart';
import 'package:gosika_ecommerce_app/models/support_ticket.dart';
import 'package:gosika_ecommerce_app/screens/account/support_tickets_screen.dart';
import 'package:gosika_ecommerce_app/services/support_ticket_service.dart';

void main() {
  testWidgets('support ticket form shows matching fields and validates them', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: SupportTicketFormScreen()));

    expect(find.text('New Support Ticket'), findsOneWidget);
    expect(find.text('Subject *'), findsOneWidget);
    expect(find.text('Category'), findsOneWidget);
    expect(find.text('Priority'), findsOneWidget);
    expect(find.text('Message / Description *'), findsOneWidget);
    expect(find.text('Attachments / Screenshots (Optional)'), findsOneWidget);
    expect(find.text('Add Images'), findsOneWidget);
    expect(find.text('General Inquiry'), findsOneWidget);
    expect(find.text('Normal Priority'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('support-ticket-submit')));
    await tester.pump();
    expect(find.text('Subject is required'), findsOneWidget);
    expect(find.text('Message is required'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('support-ticket-subject')),
      List.filled(251, 's').join(),
    );
    await tester.enterText(
      find.byKey(const ValueKey('support-ticket-description')),
      'Delivery issue details',
    );
    await tester.tap(find.byKey(const ValueKey('support-ticket-submit')));
    await tester.pump();
    expect(
      find.text('Subject must be 250 characters or fewer'),
      findsOneWidget,
    );
  });

  testWidgets('support ticket form offers the web category choices', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: SupportTicketFormScreen()));

    await tester.tap(find.byKey(const ValueKey('support-ticket-category')));
    await tester.pumpAndSettle();
    for (final category in [
      'General Inquiry',
      'Order & Delivery',
      'Payments & Refund',
      'Return Request',
      'Account & Security',
    ]) {
      expect(find.text(category), findsWidgets);
    }
    await tester.tap(find.text('Order & Delivery'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('support-ticket-priority')));
    await tester.pumpAndSettle();
    for (final priority in [
      'Low Priority',
      'Normal Priority',
      'High Priority',
    ]) {
      expect(find.text(priority), findsWidgets);
    }
  });

  test(
    'support ticket attachments match the Laravel data URL format',
    () async {
      final bytes = [1, 2, 3, 4];
      final attachment = await SupportTicketService.encodeAttachment(
        _MemoryXFile(bytes),
      );

      expect(attachment['name'], 'screenshot.png');
      expect(attachment['url'], startsWith('data:image/png;base64,'));
      expect(
        base64Decode(attachment['url']!.split(',').last),
        orderedEquals(bytes),
      );
    },
  );

  test('support ticket parses Laravel resource fields and messages', () {
    final ticket = SupportTicket.fromJson({
      'id': 'ticket-uuid',
      'ticket_number': 'TCK-AB12CD34',
      'subject': 'Delivery question',
      'description': 'Where is my order?',
      'category': 'Delivery',
      'priority': 'high',
      'status': 'open',
      'created_at': '2026-12-27T06:00:00.000000Z',
      'messages': [
        {
          'id': 'message-uuid',
          'message': 'Where is my order?',
          'sender': {'name': 'Customer', 'is_staff': false},
          'created_at': '2026-12-27T06:00:00.000000Z',
        },
      ],
    });

    expect(ticket.id, 'ticket-uuid');
    expect(ticket.ticketNumber, 'TCK-AB12CD34');
    expect(ticket.category, 'Delivery');
    expect(ticket.messages.single.message, 'Where is my order?');
    expect(ticket.messages.single.isStaff, isFalse);
  });

  test('API and storage URLs use the configured site origin', () {
    expect(kBaseUrl, '$kSiteOrigin/api/v1');
    expect(
      ApiClient.apiImage('/storage/products/item.png'),
      '$kSiteOrigin/storage/products/item.png',
    );
  });
}

class _MemoryXFile extends XFile {
  final List<int> bytes;

  _MemoryXFile(this.bytes) : super('screenshot.png');

  @override
  Future<Uint8List> readAsBytes() async => Uint8List.fromList(bytes);
}
