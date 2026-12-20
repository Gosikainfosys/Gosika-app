import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/product.dart';
import '../models/deal_product.dart';
import '../models/campaign.dart';
import '../models/product_filters.dart';

class CatalogService {
  final ApiClient _apiClient;

  CatalogService(this._apiClient);

  Future<List<Banner>> getBanners() async {
    try {
      final response = await _apiClient.dio.get('/banners');
      final dynamic resData = response.data;
      List rawList = [];
      if (resData is Map && resData.containsKey('data') && resData['data'] is List) {
        rawList = resData['data'];
      } else if (resData is List) {
        rawList = resData;
      }
      return rawList.map((e) => Banner.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Category>> getCategories() async {
    final response = await _apiClient.dio.get('/categories');
    final dynamic resData = response.data;
    List rawList = [];
    if (resData is Map && resData.containsKey('data') && resData['data'] is List) {
      rawList = resData['data'];
    } else if (resData is List) {
      rawList = resData;
    }
    return rawList.map((e) => Category.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<List<String>> getSuggestions(String query) async {
    if (query.trim().isEmpty) return [];
    try {
      final response = await _apiClient.dio.get('/products/suggestions', queryParameters: {'q': query});
      final List data = response.data['data'] ?? [];
      return data.map((e) => e.toString()).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, String>>> getBrands() async {
    try {
      final response = await _apiClient.dio.get('/brands');
      final List data = response.data['data'] ?? [];
      return data.map((e) => {
        'id': e['id'].toString(),
        'name': e['name'].toString(),
        'slug': (e['slug'] ?? e['name']).toString(),
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<DealProduct>> getDeals() async {
    try {
      final response = await _apiClient.dio.get('/deals', queryParameters: {'per_page': 12});
      final dynamic resData = response.data;
      List rawList = [];
      if (resData is Map && resData.containsKey('data') && resData['data'] is List) {
        rawList = resData['data'];
      } else if (resData is List) {
        rawList = resData;
      }
      return rawList
          .map((e) => DealProduct.fromJson(Map<String, dynamic>.from(e as Map)))
          .where((d) => d.isEligible)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Campaign>> getCampaigns() async {
    try {
      final response = await _apiClient.dio.get('/campaigns');
      final dynamic resData = response.data;
      List rawList = [];
      if (resData is Map && resData.containsKey('data') && resData['data'] is List) {
        rawList = resData['data'];
      } else if (resData is List) {
        rawList = resData;
      }
      final campaigns = rawList
          .map((e) => Campaign.fromJson(Map<String, dynamic>.from(e as Map)))
          .where((c) => c.status.toLowerCase() == 'active')
          .toList();
      campaigns.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      return campaigns;
    } catch (_) {
      return [];
    }
  }

  Future<PaginatedResponse<Product>> getProducts({
    int page = 1,
    int perPage = 20,
    String? search,
    String? categoryId,
    String? brandId,
    bool? isFeatured,
    String? sort,
    ProductFilters? filters,
  }) async {
    final Map<String, dynamic> queryParams = {
      'page': page,
      'per_page': perPage,
      'availability[]': ['in_stock', 'low_stock'],
    };

    if (filters != null) {
      final filterMap = filters.toMap();
      queryParams.addAll(filterMap);
      if (!filterMap.containsKey('availability[]') ||
          (filterMap['availability[]'] is List && (filterMap['availability[]'] as List).isEmpty)) {
        queryParams['availability[]'] = ['in_stock', 'low_stock'];
      }
    } else {
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (categoryId != null && categoryId.isNotEmpty) queryParams['category_id'] = categoryId;
      if (brandId != null && brandId.isNotEmpty) queryParams['brand_id'] = brandId;
      if (isFeatured != null) queryParams['is_featured'] = isFeatured ? 1 : 0;
      if (sort != null && sort.isNotEmpty) queryParams['sort'] = sort;
    }

    final response = await _apiClient.dio.get(
      '/products',
      queryParameters: queryParams,
      options: Options(listFormat: ListFormat.multi),
    );

    List rawList = [];
    final resData = response.data;
    if (resData is Map) {
      if (resData['data'] is List) {
        rawList = resData['data'];
      } else if (resData['data'] is Map && resData['data']['data'] is List) {
        rawList = resData['data']['data'];
      }
    } else if (resData is List) {
      rawList = resData;
    }

    final products = rawList
        .map((e) => Product.fromJson(Map<String, dynamic>.from(e as Map)))
        .where((p) => p.isEligible)
        .toList();

    Map<String, dynamic> metaJson = {};
    if (resData is Map) {
      if (resData['meta'] is Map) {
        metaJson = Map<String, dynamic>.from(resData['meta']);
      } else if (resData['data'] is Map && resData['data']['meta'] is Map) {
        metaJson = Map<String, dynamic>.from(resData['data']['meta']);
      } else if (resData['data'] is Map && resData['data']['current_page'] != null) {
        metaJson = Map<String, dynamic>.from(resData['data']);
      } else if (resData['current_page'] != null) {
        metaJson = Map<String, dynamic>.from(resData);
      }
    }

    final meta = PaginationMeta.fromJson(metaJson);

    return PaginatedResponse(
      data: products,
      meta: meta,
    );
  }

  Future<Product> getProductDetail(String uuid) async {
    try {
      final response = await _apiClient.dio.get('/products/$uuid');
      final dynamic resData = response.data;
      Map<String, dynamic> jsonMap;
      if (resData is Map) {
        if (resData.containsKey('data') && resData['data'] is Map) {
          jsonMap = Map<String, dynamic>.from(resData['data']);
        } else {
          jsonMap = Map<String, dynamic>.from(resData);
        }
      } else {
        throw Exception('Invalid product response format');
      }
      final product = Product.fromJson(jsonMap);
      if (!product.isEligible) {
        throw Exception('Product is currently unavailable or out of stock.');
      }
      return product;
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<List<Product>> getRelatedProducts(String categorySlugOrId, {String? excludeUuid}) async {
    try {
      final response = await _apiClient.dio.get(
        '/products',
        queryParameters: {
          'category': categorySlugOrId,
          'page': 1,
          'per_page': 8,
          'availability[]': ['in_stock', 'low_stock'],
        },
        options: Options(listFormat: ListFormat.multi),
      );
      List rawList = [];
      final resData = response.data;
      if (resData is Map) {
        if (resData['data'] is List) {
          rawList = resData['data'];
        } else if (resData['data'] is Map && resData['data']['data'] is List) {
          rawList = resData['data']['data'];
        }
      } else if (resData is List) {
        rawList = resData;
      }
      final products = rawList
          .map((e) => Product.fromJson(Map<String, dynamic>.from(e as Map)))
          .where((p) => p.isEligible)
          .toList();
      if (excludeUuid != null && excludeUuid.isNotEmpty) {
        return products.where((p) => p.id != excludeUuid).toList();
      }
      return products;
    } catch (_) {
      return [];
    }
  }
}
