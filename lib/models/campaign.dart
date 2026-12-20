import '../core/api_client.dart';

class Campaign {
  final String id;
  final String title;
  final String tagline;
  final String description;
  final String image;
  final String imageMobile;
  final String type;
  final String targetType;
  final List<String>? targetIds;
  final String discountType;
  final String discountValue;
  final String minOrderAmount;
  final String status;
  final int sortOrder;
  final DateTime? startDate;
  final DateTime? endDate;

  Campaign({
    required this.id,
    required this.title,
    required this.tagline,
    required this.description,
    required this.image,
    required this.imageMobile,
    required this.type,
    required this.targetType,
    this.targetIds,
    required this.discountType,
    required this.discountValue,
    required this.minOrderAmount,
    required this.status,
    required this.sortOrder,
    this.startDate,
    this.endDate,
  });

  factory Campaign.fromJson(Map<String, dynamic> json) {
    List<String>? parsedTargetIds;
    if (json['target_ids'] is List) {
      parsedTargetIds = (json['target_ids'] as List).map((e) => e.toString()).toList();
    }

    final rawMobile = json['image_mobile']?.toString();
    final cleanMobile = (rawMobile != null && rawMobile != 'null' && rawMobile.trim().isNotEmpty)
        ? rawMobile.trim()
        : '';

    return Campaign(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      tagline: json['tagline']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      image: json['image']?.toString() ?? '',
      imageMobile: cleanMobile,
      type: json['type']?.toString() ?? 'promo',
      targetType: json['target_type']?.toString() ?? 'all',
      targetIds: parsedTargetIds,
      discountType: json['discount_type']?.toString() ?? 'percentage',
      discountValue: json['discount_value']?.toString() ?? '',
      minOrderAmount: json['min_order_amount']?.toString() ?? '',
      status: json['status']?.toString() ?? 'active',
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      startDate: json['start_date'] != null ? DateTime.tryParse(json['start_date'].toString()) : null,
      endDate: json['end_date'] != null ? DateTime.tryParse(json['end_date'].toString()) : null,
    );
  }

  String getImageUrl(bool isMobile) {
    final raw = (isMobile && imageMobile.isNotEmpty) ? imageMobile : image;
    return ApiClient.apiImage(raw);
  }

  String? get discountText {
    if (discountValue.isEmpty || discountValue == '0' || discountValue == '0.00' || discountValue.toLowerCase() == 'null') {
      return null;
    }
    final val = double.tryParse(discountValue);
    if (val == null || val <= 0) return null;

    final formattedVal = val % 1 == 0 ? val.toInt().toString() : val.toStringAsFixed(2);
    if (discountType == 'percentage') {
      return 'Up to $formattedVal% OFF';
    } else {
      return 'Save NPR $formattedVal';
    }
  }
}
