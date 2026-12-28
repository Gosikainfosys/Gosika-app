class NotificationItem {
  final String id;
  final String? type;
  final String title;
  final String message;
  final String? link;
  final DateTime? readAt;
  final DateTime? createdAt;

  NotificationItem({
    required this.id,
    this.type,
    required this.title,
    required this.message,
    this.link,
    this.readAt,
    this.createdAt,
  });

  bool get isRead => readAt != null;

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    return NotificationItem(
      id: json['id']?.toString() ?? '',
      type: (json['category'] ?? json['type'])?.toString().toLowerCase(),
      title: json['title']?.toString() ?? 'Notification',
      message: json['message']?.toString() ?? json['body']?.toString() ?? '',
      link: json['link']?.toString(),
      readAt: json['read_at'] != null ? DateTime.tryParse(json['read_at'].toString()) : null,
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
    );
  }
}

class NotificationResponse {
  final List<NotificationItem> notifications;
  final int unreadCount;

  NotificationResponse({
    required this.notifications,
    required this.unreadCount,
  });

  factory NotificationResponse.fromJson(Map<String, dynamic> json) {
    final responseData = json['data'];
    final nestedData = responseData is Map<String, dynamic> ? responseData : null;
    final rawList = responseData is List
        ? responseData
        : nestedData?['data'] is List
        ? nestedData!['data'] as List
        : json['notifications'];

    if (rawList is! List) {
      throw const FormatException('Invalid notifications response: data list missing.');
    }

    final list = rawList.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid notifications response: item is not an object.');
      }
      return NotificationItem.fromJson(item);
    }).toList();

    final outerMeta = json['meta'] is Map<String, dynamic> ? json['meta'] as Map<String, dynamic> : null;
    final nestedMeta = nestedData?['meta'] is Map<String, dynamic> ? nestedData!['meta'] as Map<String, dynamic> : null;
    final rawUnreadCount = outerMeta?['unread_count'] ?? nestedMeta?['unread_count'] ?? json['unread_count'];
    final unreadCount = rawUnreadCount is num
        ? rawUnreadCount.toInt()
        : int.tryParse(rawUnreadCount?.toString() ?? '') ?? list.where((n) => !n.isRead).length;

    return NotificationResponse(
      notifications: list,
      unreadCount: unreadCount,
    );
  }
}
