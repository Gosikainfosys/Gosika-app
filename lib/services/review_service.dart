import 'dart:io';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/review.dart';
import '../models/product.dart';

class ReviewService {
  final ApiClient _apiClient;

  ReviewService(this._apiClient);

  Future<List<CustomerReview>> getReviews({int perPage = 12, String? orderId, String? status}) async {
    try {
      final response = await _apiClient.dio.get('/customer/reviews', queryParameters: {
        'per_page': perPage,
        if (orderId != null && orderId.isNotEmpty) 'order_id': orderId,
        if (status != null && status.isNotEmpty) 'status': status,
      });
      final List data = response.data['data'] as List? ?? [];
      return data.map((e) => CustomerReview.fromJson(e as Map<String, dynamic>)).toList();
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<PaginatedResponse<CustomerReview>> getProductReviews(String productUuid, {int page = 1, int perPage = 10}) async {
    try {
      final response = await _apiClient.dio.get('/marketplace/products/$productUuid/reviews', queryParameters: {
        'page': page,
        'per_page': perPage,
      });
      final resData = response.data;
      List rawList = [];
      if (resData is Map) {
        if (resData['data'] is List) {
          rawList = resData['data'];
        } else if (resData['data'] is Map && resData['data']['data'] is List) {
          rawList = resData['data']['data'];
        }
      } else if (resData is List) {
        rawList = resData;
      }
      final reviews = rawList.map((e) => CustomerReview.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      PaginationMeta meta = PaginationMeta(currentPage: page, lastPage: 1, perPage: perPage, total: reviews.length);
      if (resData is Map && resData['meta'] != null) {
        meta = PaginationMeta.fromJson(resData['meta']);
      }
      return PaginatedResponse(data: reviews, meta: meta);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<List<PendingReviewItem>> getPendingReviews({int perPage = 12, String? orderId}) async {
    try {
      final response = await _apiClient.dio.get('/customer/reviews/pending', queryParameters: {
        'per_page': perPage,
        if (orderId != null && orderId.isNotEmpty) 'order_id': orderId,
      });
      final List data = response.data['data'] as List? ?? [];
      return data.map((e) => PendingReviewItem.fromJson(e as Map<String, dynamic>)).toList();
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<CustomerReview> submitReview({
    required String productUuid,
    required int rating,
    String? title,
    String? body,
    String? orderItemId,
    List<File>? photoFiles,
  }) async {
    try {
      dynamic payload;
      if (photoFiles != null && photoFiles.isNotEmpty) {
        final formData = FormData.fromMap({
          'rating': rating,
          if (title != null && title.isNotEmpty) 'title': title,
          if (body != null && body.isNotEmpty) 'body': body,
          if (orderItemId != null && orderItemId.isNotEmpty) 'order_item_id': orderItemId,
        });

        for (var file in photoFiles) {
          final filename = file.uri.pathSegments.last;
          formData.files.add(MapEntry(
            'photos[]',
            await MultipartFile.fromFile(file.path, filename: filename),
          ));
        }
        payload = formData;
      } else {
        payload = {
          'rating': rating,
          if (title != null && title.isNotEmpty) 'title': title,
          if (body != null && body.isNotEmpty) 'body': body,
          if (orderItemId != null && orderItemId.isNotEmpty) 'order_item_id': orderItemId,
        };
      }

      final response = await _apiClient.dio.post(
        '/marketplace/products/$productUuid/reviews',
        data: payload,
      );

      final data = response.data['data'] ?? response.data;
      return CustomerReview.fromJson(data as Map<String, dynamic>);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }
}
