import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';

import '../core/api_client.dart';
import '../models/product.dart';
import '../models/return_model.dart';

class ReturnService {
  final ApiClient _apiClient;

  ReturnService(this._apiClient);

  Future<PaginatedResponse<ReturnRequest>> getReturns({
    int page = 1,
    int perPage = 15,
    String? status,
    String? requestType,
    String? search,
  }) async {
    try {
      final response = await _apiClient.dio.get(
        '/customer/returns',
        queryParameters: {
          'page': page,
          'per_page': perPage,
          if (status != null && status.isNotEmpty) 'status': status,
          if (requestType != null && requestType.isNotEmpty)
            'request_type': requestType,
          if (search != null && search.isNotEmpty) 'search': search,
        },
      );

      final List data = response.data['data'] as List? ?? [];
      final returns = data
          .map((e) => ReturnRequest.fromJson(e as Map<String, dynamic>))
          .toList();

      PaginationMeta meta = PaginationMeta(
        currentPage: page,
        lastPage: 1,
        total: returns.length,
        perPage: perPage,
      );
      if (response.data['meta'] != null) {
        meta = PaginationMeta.fromJson(response.data['meta']);
      }

      return PaginatedResponse(data: returns, meta: meta);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<ReturnRequest> getReturn(String returnId) async {
    try {
      final response = await _apiClient.dio.get('/customer/returns/$returnId');
      final data = response.data['data'] ?? response.data;
      return ReturnRequest.fromJson(Map<String, dynamic>.from(data as Map));
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<ReturnSubmissionResult> submitReturn({
    required String orderId,
    required String orderItemId,
    required String requestType,
    required String reasonType,
    required String reason,
    required int quantity,
    String? preferredResolution,
    String? returnMethod,
    List<PlatformFile> media = const [],
  }) async {
    try {
      final fields = <String, dynamic>{
        'order_id': orderId,
        'order_item_id': orderItemId,
        'request_type': requestType,
        'reason_type': reasonType,
        'reason': reason,
        'quantity': quantity,
        if (preferredResolution != null && preferredResolution.isNotEmpty)
          'preferred_resolution': preferredResolution,
        if (returnMethod != null && returnMethod.isNotEmpty)
          'return_method': returnMethod,
      };

      final response = await _apiClient.dio.post(
        '/customer/returns',
        data: fields,
      );
      final data = response.data['data'] ?? response.data;
      var request = ReturnRequest.fromJson(data as Map<String, dynamic>);
      String? mediaUploadError;

      if (media.isNotEmpty) {
        try {
          request = await uploadMedia(request.id, media);
        } catch (error) {
          mediaUploadError = error.toString();
        }
      }

      return ReturnSubmissionResult(
        request: request,
        mediaUploadError: mediaUploadError,
      );
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<ReturnRequest> uploadMedia(
    String returnId,
    List<PlatformFile> media,
  ) async {
    try {
      final formData = FormData();
      for (final file in media) {
        final path = file.path;
        if (path != null && path.isNotEmpty) {
          formData.files.add(
            MapEntry(
              'media[]',
              await MultipartFile.fromFile(path, filename: file.name),
            ),
          );
        } else if (file.bytes != null) {
          formData.files.add(
            MapEntry(
              'media[]',
              MultipartFile.fromBytes(file.bytes!, filename: file.name),
            ),
          );
        } else {
          throw StateError('The selected file "${file.name}" is unavailable.');
        }
      }

      final response = await _apiClient.dio.post(
        '/customer/returns/$returnId/media',
        data: formData,
      );
      final data = response.data['data'] ?? response.data;
      return ReturnRequest.fromJson(Map<String, dynamic>.from(data as Map));
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<void> cancelReturn(String returnId) async {
    try {
      await _apiClient.dio.post('/customer/returns/$returnId/cancel');
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }
}

class ReturnSubmissionResult {
  final ReturnRequest request;
  final String? mediaUploadError;

  const ReturnSubmissionResult({required this.request, this.mediaUploadError});
}
