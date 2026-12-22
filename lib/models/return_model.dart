import '../core/api_client.dart';

class ReturnRequest {
  final String id;
  final String returnNumber;
  final String requestType;
  final String? requestTypeLabel;
  final String? reasonType;
  final String reason;
  final int quantity;
  final double refundAmount;
  final String preferredResolution;
  final String status;
  final String? statusLabel;
  final String? response;
  final DateTime? windowExpiresAt;
  final String? productName;
  final String? productImage;
  final String orderId;
  final String orderNumber;
  final String? returnMethod;
  final String? pickupInstructions;
  final String? inspectionCondition;
  final String? inspectionConditionLabel;
  final String? inspectionNotes;
  final DateTime? inspectedAt;
  final DateTime? exchangeDispatchedAt;
  final DateTime? replacementDispatchedAt;
  final DateTime? closedAt;
  final List<ReturnMedia> media;
  final List<ReturnStatusEvent> statusHistory;
  final DateTime? createdAt;
  final DateTime? reviewedAt;

  ReturnRequest({
    required this.id,
    required this.returnNumber,
    required this.requestType,
    this.requestTypeLabel,
    this.reasonType,
    required this.reason,
    required this.quantity,
    required this.refundAmount,
    required this.preferredResolution,
    required this.status,
    this.statusLabel,
    this.response,
    this.windowExpiresAt,
    this.productName,
    this.productImage,
    required this.orderId,
    required this.orderNumber,
    this.returnMethod,
    this.pickupInstructions,
    this.inspectionCondition,
    this.inspectionConditionLabel,
    this.inspectionNotes,
    this.inspectedAt,
    this.exchangeDispatchedAt,
    this.replacementDispatchedAt,
    this.closedAt,
    this.media = const [],
    this.statusHistory = const [],
    this.createdAt,
    this.reviewedAt,
  });

  String get formattedRequestTypeLabel {
    if (requestTypeLabel != null && requestTypeLabel!.isNotEmpty) {
      return requestTypeLabel!;
    }
    switch (requestType.toLowerCase()) {
      case 'return_refund':
      case 'return':
        return 'Return & Refund';
      case 'exchange':
        return 'Exchange';
      case 'replacement':
        return 'Replacement';
      default:
        return requestType.replaceAll('_', ' ').toUpperCase();
    }
  }

  String get formattedStatusLabel {
    if (statusLabel != null && statusLabel!.isNotEmpty) {
      return statusLabel!;
    }
    switch (status.toLowerCase()) {
      case 'requested':
        return 'Requested';
      case 'under_review':
        return 'Under Review';
      case 'approved':
        return 'Approved';
      case 'pickup_arranged':
        return 'Pickup Arranged';
      case 'collected':
        return 'Collected';
      case 'inspected':
        return 'Inspected';
      case 'exchange_dispatched':
        return 'Exchange Dispatched';
      case 'replacement_dispatched':
        return 'Replacement Dispatched';
      case 'refund_pending':
        return 'Refund Pending';
      case 'refunded':
        return 'Refunded';
      case 'completed':
        return 'Completed';
      case 'rejected':
        return 'Rejected';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status
            .split('_')
            .map(
              (word) => word.isEmpty
                  ? word
                  : '${word[0].toUpperCase()}${word.substring(1)}',
            )
            .join(' ');
    }
  }

  factory ReturnRequest.fromJson(Map<String, dynamic> json) {
    final rawImg = json['product_image']?.toString();
    final rawMedia = json['media'];
    final rawHistory = json['status_history'];

    return ReturnRequest(
      id: json['id']?.toString() ?? '',
      returnNumber:
          json['return_number']?.toString() ?? json['id']?.toString() ?? '',
      requestType: json['request_type']?.toString() ?? 'return_refund',
      requestTypeLabel: json['request_type_label']?.toString(),
      reasonType: json['reason_type']?.toString(),
      reason: json['reason']?.toString() ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      refundAmount:
          double.tryParse(json['refund_amount']?.toString() ?? '0') ?? 0.0,
      preferredResolution: json['preferred_resolution']?.toString() ?? 'refund',
      status: json['status']?.toString() ?? 'requested',
      statusLabel: json['status_label']?.toString(),
      response: json['response']?.toString(),
      windowExpiresAt: json['window_expires_at'] != null
          ? DateTime.tryParse(json['window_expires_at'].toString())
          : null,
      productName: json['product_name']?.toString() ?? 'Item',
      productImage: rawImg != null && rawImg.isNotEmpty
          ? ApiClient.apiImage(rawImg)
          : null,
      orderId: json['order_id']?.toString() ?? '',
      orderNumber: json['order_number']?.toString() ?? '',
      returnMethod: json['return_method']?.toString(),
      pickupInstructions: json['pickup_instructions']?.toString(),
      inspectionCondition: json['inspection_condition']?.toString(),
      inspectionConditionLabel: json['inspection_condition_label']?.toString(),
      inspectionNotes: json['inspection_notes']?.toString(),
      inspectedAt: _parseDate(json['inspected_at']),
      exchangeDispatchedAt: _parseDate(json['exchange_dispatched_at']),
      replacementDispatchedAt: _parseDate(json['replacement_dispatched_at']),
      closedAt: _parseDate(json['closed_at']),
      media: rawMedia is List
          ? rawMedia
                .whereType<Map<String, dynamic>>()
                .map(ReturnMedia.fromJson)
                .toList()
          : const [],
      statusHistory: rawHistory is List
          ? rawHistory
                .whereType<Map<String, dynamic>>()
                .map(ReturnStatusEvent.fromJson)
                .toList()
          : const [],
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      reviewedAt: json['reviewed_at'] != null
          ? DateTime.tryParse(json['reviewed_at'].toString())
          : null,
    );
  }
}

DateTime? _parseDate(dynamic value) {
  return value == null ? null : DateTime.tryParse(value.toString());
}

class ReturnMedia {
  final String id;
  final String type;
  final String? url;
  final String? mimeType;
  final String? originalName;
  final int? size;

  const ReturnMedia({
    required this.id,
    required this.type,
    this.url,
    this.mimeType,
    this.originalName,
    this.size,
  });

  factory ReturnMedia.fromJson(Map<String, dynamic> json) {
    final rawUrl = json['url']?.toString();
    return ReturnMedia(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'photo',
      url: rawUrl == null || rawUrl.isEmpty ? null : ApiClient.apiImage(rawUrl),
      mimeType: json['mime_type']?.toString(),
      originalName: json['original_name']?.toString(),
      size: (json['size'] as num?)?.toInt(),
    );
  }
}

class ReturnStatusEvent {
  final String? from;
  final String to;
  final String? notes;
  final String? changedBy;
  final DateTime? at;

  const ReturnStatusEvent({
    this.from,
    required this.to,
    this.notes,
    this.changedBy,
    this.at,
  });

  factory ReturnStatusEvent.fromJson(Map<String, dynamic> json) {
    return ReturnStatusEvent(
      from: json['from']?.toString(),
      to: json['to']?.toString() ?? '',
      notes: json['notes']?.toString(),
      changedBy: json['changed_by']?.toString(),
      at: _parseDate(json['at']),
    );
  }
}
