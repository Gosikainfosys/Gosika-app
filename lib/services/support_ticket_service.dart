import 'dart:convert';

import 'package:image_picker/image_picker.dart';

import '../core/api_client.dart';
import '../models/support_ticket.dart';

class SupportTicketService {
  final ApiClient _apiClient;

  SupportTicketService(this._apiClient);

  static Future<Map<String, String>> encodeAttachment(XFile image) async {
    final extension = image.name.split('.').last.toLowerCase();
    final mimeType = switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'heic' => 'image/heic',
      _ => 'image/jpeg',
    };
    return {
      'name': image.name,
      'url': 'data:$mimeType;base64,${base64Encode(await image.readAsBytes())}',
    };
  }

  Future<List<SupportTicket>> getTickets() async {
    try {
      final response = await _apiClient.dio.get(
        '/customer/support/tickets',
        queryParameters: const {'per_page': 100},
      );
      final data = _unwrap(response.data);
      if (data is! List) {
        throw const FormatException('Unexpected support ticket list response.');
      }
      return data
          .map(
            (ticket) => SupportTicket.fromJson(
              Map<String, dynamic>.from(ticket as Map),
            ),
          )
          .toList();
    } catch (error) {
      throw Exception(ApiClient.parseError(error));
    }
  }

  Future<SupportTicket> getTicket(String ticketId) async {
    try {
      final response = await _apiClient.dio.get(
        '/customer/support/tickets/$ticketId',
      );
      return _ticketFromResponse(response.data);
    } catch (error) {
      throw Exception(ApiClient.parseError(error));
    }
  }

  Future<SupportTicket> createTicket({
    required String subject,
    required String description,
    required String category,
    required String priority,
    List<Map<String, String>> attachments = const [],
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/customer/support/tickets',
        data: {
          'subject': subject,
          'description': description,
          'category': category,
          'priority': priority,
          'attachments': attachments,
        },
      );
      return _ticketFromResponse(response.data);
    } catch (error) {
      throw Exception(ApiClient.parseError(error));
    }
  }

  Future<SupportTicket> sendMessage(String ticketId, String message) async {
    try {
      final response = await _apiClient.dio.post(
        '/customer/support/tickets/$ticketId/messages',
        data: {'message': message},
      );
      return _ticketFromResponse(response.data);
    } catch (error) {
      throw Exception(ApiClient.parseError(error));
    }
  }

  Future<SupportTicket> closeTicket(String ticketId) async {
    try {
      final response = await _apiClient.dio.post(
        '/customer/support/tickets/$ticketId/close',
      );
      return _ticketFromResponse(response.data);
    } catch (error) {
      throw Exception(ApiClient.parseError(error));
    }
  }

  SupportTicket _ticketFromResponse(dynamic response) {
    final data = _unwrap(response);
    if (data is! Map) {
      throw const FormatException('Unexpected support ticket response.');
    }
    return SupportTicket.fromJson(Map<String, dynamic>.from(data));
  }

  dynamic _unwrap(dynamic response) {
    if (response is Map && response.containsKey('data')) {
      var data = response['data'];
      if (data is Map && data.containsKey('data')) {
        data = data['data'];
      }
      return data;
    }
    return response;
  }
}
