String pushNotificationRoute(Map<String, dynamic> data) {
  final type = data['type']?.toString();
  final screen = data['screen']?.toString();

  if (type == 'chat_message' || screen == 'chat') {
    final conversationId = data['conversation_id']?.toString().trim();
    if (conversationId == null || conversationId.isEmpty) {
      return '/messages';
    }

    return '/messages/conversations/${Uri.encodeComponent(conversationId)}';
  }

  if (type == 'order_status' || screen == 'order_details') {
    final orderId = (data['order_id'] ?? data['order_uuid'])?.toString().trim();
    if (orderId != null && orderId.isNotEmpty) {
      return '/orders/${Uri.encodeComponent(orderId)}';
    }
  }

  return '/notifications';
}
