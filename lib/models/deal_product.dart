class DealProduct {
  final String id;
  final String name;
  final String slug;
  final double price;
  final double? compareAtPrice;
  final String? imageUrl;
  final String? brandName;
  final double ratingAvg;
  final int ratingCount;
  final String stockStatus;
  final String status;

  DealProduct({
    required this.id,
    required this.name,
    required this.slug,
    required this.price,
    this.compareAtPrice,
    this.imageUrl,
    this.brandName,
    required this.ratingAvg,
    required this.ratingCount,
    required this.stockStatus,
    required this.status,
  });

  bool get isEligible {
    final s = status.trim().toLowerCase();
    final ss = stockStatus.trim().toLowerCase();
    final bool isPub = s == 'published' || s == 'active' || s.isEmpty;
    final bool isAvail = ss == 'in_stock' || ss == 'low_stock';
    return isPub && isAvail;
  }

  factory DealProduct.fromJson(Map<String, dynamic> json) {
    return DealProduct(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      compareAtPrice: json['compare_at_price'] != null
          ? double.tryParse(json['compare_at_price'].toString())
          : null,
      imageUrl: (json['primary_image'] is Map ? json['primary_image']['url'] : json['primary_image'])?.toString() ?? json['image']?.toString(),
      brandName: json['brand'] is Map ? json['brand']['name']?.toString() : json['brand_name']?.toString(),
      ratingAvg: double.tryParse(json['rating_avg']?.toString() ?? '0') ?? 0.0,
      ratingCount: json['rating_count'] is int ? json['rating_count'] : int.tryParse(json['rating_count']?.toString() ?? '0') ?? 0,
      stockStatus: json['stock_status']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
    );
  }

  int get discountPercentage {
    if (compareAtPrice == null || compareAtPrice! <= price) return 0;
    return (((compareAtPrice! - price) / compareAtPrice!) * 100).round();
  }
}
