class SupportTicket {
  final String id;
  final String ticketNumber;
  final String subject;
  final String description;
  final String category;
  final String priority;
  final String status;
  final DateTime? createdAt;
  final List<SupportTicketMessage> messages;

  const SupportTicket({
    required this.id,
    required this.ticketNumber,
    required this.subject,
    required this.description,
    required this.category,
    required this.priority,
    required this.status,
    this.createdAt,
    this.messages = const [],
  });

  factory SupportTicket.fromJson(Map<String, dynamic> json) {
    final rawMessages = json['messages'] as List? ?? const [];
    return SupportTicket(
      id: json['id']?.toString() ?? '',
      ticketNumber: json['ticket_number']?.toString() ?? '',
      subject: json['subject']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      category: json['category']?.toString() ?? 'General',
      priority: json['priority']?.toString() ?? 'normal',
      status: json['status']?.toString() ?? 'open',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      messages: rawMessages
          .map(
            (message) => SupportTicketMessage.fromJson(
              Map<String, dynamic>.from(message as Map),
            ),
          )
          .toList(),
    );
  }
}

class SupportTicketMessage {
  final String id;
  final String message;
  final String senderName;
  final bool isStaff;
  final DateTime? createdAt;

  const SupportTicketMessage({
    required this.id,
    required this.message,
    required this.senderName,
    required this.isStaff,
    this.createdAt,
  });

  factory SupportTicketMessage.fromJson(Map<String, dynamic> json) {
    final sender = json['sender'] is Map
        ? Map<String, dynamic>.from(json['sender'] as Map)
        : const <String, dynamic>{};
    return SupportTicketMessage(
      id: json['id']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      senderName: sender['name']?.toString() ?? 'Support',
      isStaff: sender['is_staff'] == true,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}
