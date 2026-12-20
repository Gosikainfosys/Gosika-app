import '../core/api_client.dart';

class Campaign {
  final String id;
  final String title;
  final String tagline;
  final String description;
  final String image;
  final String imageMobile;
  final String type;
  final String discountType;
  final String discountValue;
  final String status;
  final int sortOrder;
  final DateTime startDate;
  final DateTime endDate;

  Campaign({
    required this.id,
    required this.title,
    required this.tagline,
    required this.description,
    required this.image,
    required this.imageMobile,
    required this.type,
    required this.discountType,
    required this.discountValue,
    required this.status,
    required this.sortOrder,
    required this.startDate,
    required this.endDate,
  });

  factory Campaign.fromJson(Map<String, dynamic> json) {
    return Campaign(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      tagline: json['tagline']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      image: json['image']?.toString() ?? '',
      imageMobile: json['image_mobile']?.toString() ?? '',
      type: json['type']?.toString() ?? 'promotion',
      discountType: json['discount_type']?.toString() ?? 'percentage',
      discountValue: json['discount_value']?.toString() ?? '0',
      status: json['status']?.toString() ?? 'active',
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      startDate: DateTime.tryParse(json['start_date']?.toString() ?? '') ?? DateTime.now(),
      endDate: DateTime.tryParse(json['end_date']?.toString() ?? '') ?? DateTime.now().add(const Duration(days: 30)),
    );
  }

  String getImageUrl(bool isMobile) {
    final raw = (isMobile && imageMobile.isNotEmpty) ? imageMobile : image;
    return ApiClient.apiImage(raw);
  }

  String get discountText {
    if (discountValue.isEmpty || discountValue == '0' || discountValue == '0.00') return '';
    if (discountType == 'percentage') {
      return 'Up to $discountValue% OFF';
    } else {
      return 'Save NPR $discountValue';
    }
  }
}
