import '../core/api_client.dart';

class Product {
  final String id;
  final String? productCode;
  final String name;
  final String slug;
  final String? description;
  final String? shortDescription;
  final Map<String, dynamic> specifications;
  final String? sku;
  final double price;
  final double? compareAtPrice;
  final int quantity;
  final String stockStatus;
  final String? image;
  final List<String> images;
  final List<ProductVariant> variants;
  final double ratingAvg;
  final int ratingCount;
  final bool isFeatured;
  final String status;
  final String? categoryId;
  final String? categoryName;
  final Category? category;
  final Map<String, dynamic>? brand;
  final Map<String, dynamic>? store;

  bool get isEligible {
    final s = status.trim().toLowerCase();
    final ss = stockStatus.trim().toLowerCase();
    final bool isPub = s == 'published';
    final bool isAvail = ss == 'in_stock' || ss == 'low_stock';
    return isPub && isAvail;
  }

  Product({
    required this.id,
    this.productCode,
    required this.name,
    required this.slug,
    this.description,
    this.shortDescription,
    this.specifications = const {},
    this.sku,
    required this.price,
    this.compareAtPrice,
    this.quantity = 0,
    required this.stockStatus,
    this.image,
    required this.images,
    required this.variants,
    required this.ratingAvg,
    required this.ratingCount,
    required this.isFeatured,
    required this.status,
    this.categoryId,
    this.categoryName,
    this.category,
    this.brand,
    this.store,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    List<String> parsedImages = [];
    final rawImages = json['images'];
    if (rawImages is List) {
      for (var e in rawImages) {
        String? rawUrl;
        if (e is String) {
          rawUrl = e;
        } else if (e is Map) {
          rawUrl = e['url']?.toString() ?? e['image']?.toString() ?? e['path']?.toString();
        }
        if (rawUrl != null && rawUrl.isNotEmpty) {
          final formatted = ApiClient.apiImage(rawUrl);
          if (formatted.isNotEmpty && !parsedImages.contains(formatted)) {
            parsedImages.add(formatted);
          }
        }
      }
    }

    String? primaryImgRaw;
    if (json['primary_image'] is Map) {
      primaryImgRaw = json['primary_image']['url']?.toString() ?? json['primary_image']['image']?.toString();
    } else if (json['primary_image'] is String) {
      primaryImgRaw = json['primary_image'].toString();
    } else if (json['image'] is Map) {
      primaryImgRaw = json['image']['url']?.toString() ?? json['image']['image']?.toString();
    } else if (json['image'] is String) {
      primaryImgRaw = json['image'].toString();
    }

    final primaryImg = ApiClient.apiImage(primaryImgRaw);
    if (primaryImg.isNotEmpty && !parsedImages.contains(primaryImg)) {
      parsedImages.insert(0, primaryImg);
    }

    Category? parsedCategory;
    if (json['category'] is Map<String, dynamic>) {
      parsedCategory = Category.fromJson(json['category']);
    }

    final String? parsedCatId = json['category_id']?.toString() ?? parsedCategory?.id ??
        (json['category'] is Map ? json['category']['id']?.toString() : json['category']?.toString());

    final String? parsedCatName = json['category_name']?.toString() ?? parsedCategory?.name ??
        (json['category'] is Map ? json['category']['name']?.toString() : null);

    Map<String, dynamic> parsedSpecs = {};
    if (json['specifications'] is Map) {
      parsedSpecs = Map<String, dynamic>.from(json['specifications']);
    }

    return Product(
      id: json['id']?.toString() ?? '',
      productCode: json['product_code']?.toString(),
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      description: json['description']?.toString(),
      shortDescription: json['short_description']?.toString(),
      specifications: parsedSpecs,
      sku: json['sku']?.toString(),
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      compareAtPrice: json['compare_at_price'] != null
          ? double.tryParse(json['compare_at_price'].toString())
          : null,
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      stockStatus: json['stock_status']?.toString() ?? '',
      image: primaryImg.isNotEmpty ? primaryImg : (parsedImages.isNotEmpty ? parsedImages.first : null),
      images: parsedImages,
      variants: (json['variants'] as List?)
              ?.map((e) => ProductVariant.fromJson(e is Map ? Map<String, dynamic>.from(e) : {}))
              .toList() ??
          [],
      ratingAvg: double.tryParse(json['rating_avg']?.toString() ?? '0') ?? 0.0,
      ratingCount: json['rating_count'] is int ? json['rating_count'] : int.tryParse(json['rating_count']?.toString() ?? '0') ?? 0,
      isFeatured: json['is_featured'] == 1 || json['is_featured'] == true || json['is_featured'] == '1',
      status: json['status']?.toString() ?? '',
      categoryId: parsedCatId,
      categoryName: parsedCatName,
      category: parsedCategory,
      brand: json['brand'] is Map ? Map<String, dynamic>.from(json['brand']) : null,
      store: json['store'] is Map ? Map<String, dynamic>.from(json['store']) : null,
    );
  }
}

class ProductVariant {
  final String id;
  final String sku;
  final String? name;
  final double price;
  final double? compareAtPrice;
  final int quantity;
  final String stockStatus;
  final Map<String, String> options;
  final List<Map<String, String>> attributes;
  final bool isDefault;
  final String? image;

  ProductVariant({
    required this.id,
    required this.sku,
    this.name,
    required this.price,
    this.compareAtPrice,
    required this.quantity,
    required this.stockStatus,
    required this.options,
    required this.attributes,
    required this.isDefault,
    this.image,
  });

  factory ProductVariant.fromJson(Map<String, dynamic> json) {
    return ProductVariant(
      id: json['id']?.toString() ?? '',
      sku: json['sku']?.toString() ?? '',
      name: json['name']?.toString(),
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      compareAtPrice: json['compare_at_price'] != null ? double.tryParse(json['compare_at_price'].toString()) : null,
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      stockStatus: json['stock_status']?.toString() ?? 'in_stock',
      options: (json['options'] is Map)
          ? Map<String, String>.from((json['options'] as Map).map((k, v) => MapEntry(k.toString(), v?.toString() ?? '')))
          : {},
      attributes: (json['attributes'] is List)
          ? (json['attributes'] as List).map((e) => Map<String, String>.from((e is Map ? e : {}).map((k, v) => MapEntry(k.toString(), v?.toString() ?? '')))).toList()
          : [],
      isDefault: json['is_default'] == true || json['is_default'] == 1 || json['is_default'] == '1',
      image: json['image'] != null ? ApiClient.apiImage(json['image'].toString()) : null,
    );
  }
}

class Category {
  final String id;
  final String? parentId;
  final String name;
  final String slug;
  final String? icon;
  final String? image;
  final int productsCount;
  final List<Category> children;

  Category({
    required this.id,
    required this.name,
    required this.slug,
    this.parentId,
    this.icon,
    this.image,
    this.productsCount = 0,
    this.children = const [],
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    final rawChildren = json['children'];
    return Category(
      id: json['id']?.toString() ?? '',
      parentId: json['parent_id']?.toString(),
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      icon: json['icon']?.toString() ?? json['icon_url']?.toString(),
      image: json['image_url']?.toString() ?? json['image']?.toString(),
      productsCount:
          int.tryParse(json['products_count']?.toString() ?? '') ?? 0,
      children: rawChildren is List
          ? rawChildren
              .whereType<Map>()
              .map((child) =>
                  Category.fromJson(Map<String, dynamic>.from(child)))
              .toList()
          : const [],
    );
  }
}

class Banner {
  final String id;
  final String? title;
  final String? description;
  final String imageUrl;
  final String? link;
  final String? linkType;
  final String? linkId;
  final int? position;

  Banner({
    required this.id,
    required this.title,
    required this.description,
    required this.imageUrl,
    this.link,
    this.linkType,
    this.linkId,
    this.position,
  });

  factory Banner.fromJson(Map<String, dynamic> json) {
    return Banner(
      id: json['id']?.toString() ?? '',
      title: json['title'] as String?,
      description: json['description'] as String?,
      imageUrl: (json['image'] ?? json['image_url'] ?? json['imageUrl'] ?? '').toString(),
      link: json['link'] as String?,
      linkType: json['link_type'] as String?,
      linkId: json['link_id']?.toString(),
      position: json['position'] is int
          ? json['position']
          : int.tryParse(json['position']?.toString() ?? ''),
    );
  }
}

class PaginatedResponse<T> {
  final List<T> data;
  final PaginationMeta meta;

  PaginatedResponse({required this.data, required this.meta});
}

class PaginationMeta {
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;

  PaginationMeta({
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    required this.total,
  });

  factory PaginationMeta.fromJson(Map<String, dynamic> json) {
    final pagination = json['pagination'] ?? json;
    return PaginationMeta(
      currentPage: pagination['current_page'] ?? 1,
      lastPage: pagination['last_page'] ?? 1,
      perPage: pagination['per_page'] ?? 20,
      total: pagination['total'] ?? 0,
    );
  }
}
