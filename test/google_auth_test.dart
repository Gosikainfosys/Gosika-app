import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/core/constants.dart';
import 'package:gosika_ecommerce_app/models/user.dart';

void main() {
  group('Native Google Sign-In & API Verification Tests', () {
    test('1. Native Google endpoint URL is POST /api/v1/auth/google/native', () {
      final nativeEndpointUri = Uri.parse('$kBaseUrl/auth/google/native');
      expect(nativeEndpointUri.scheme, equals('https'));
      expect(nativeEndpointUri.host, equals('gosika.sital.info.np'));
      expect(nativeEndpointUri.path, equals('/api/v1/auth/google/native'));
    });

    test('2. Response envelope parsing and role/status validation', () {
      final successEnvelope = {
        'success': true,
        'message': 'Google login successful.',
        'data': {
          'token': 'sanctum_bearer_token_native_123',
          'user': {
            'id': 'usr-native-123',
            'name': 'Native User',
            'first_name': 'Native',
            'last_name': 'User',
            'email': 'nativeuser@example.com',
            'status': 'active',
            'roles': ['customer'],
            'email_verified_at': '2026-12-01T00:00:00.000000Z',
          }
        },
        'meta': {}
      };

      expect(successEnvelope['success'], isTrue);
      final data = successEnvelope['data'] as Map<String, dynamic>;
      final user = User.fromJson(data['user'] as Map<String, dynamic>);
      expect(user.id, equals('usr-native-123'));
      expect(user.email, equals('nativeuser@example.com'));
      expect(user.status, equals('active'));
      expect(user.roles, contains('customer'));
    });

    test('3. Non-customer vendor account is flagged and prevented from customer login', () {
      final vendorEnvelope = {
        'success': true,
        'data': {
          'token': 'vendor_token',
          'user': {
            'id': 'usr-vendor',
            'name': 'Vendor Admin',
            'first_name': 'Vendor',
            'last_name': 'Admin',
            'email': 'vendor@example.com',
            'status': 'active',
            'roles': ['vendor'],
          }
        }
      };

      final data = vendorEnvelope['data'] as Map<String, dynamic>;
      final user = User.fromJson(data['user'] as Map<String, dynamic>);
      final isCustomer = user.roles.contains('customer') || user.roles.contains('user');
      expect(isCustomer, isFalse);
    });

    test('4. Inactive user account validation', () {
      final inactiveEnvelope = {
        'success': true,
        'data': {
          'token': 'inactive_token',
          'user': {
            'id': 'usr-inactive',
            'name': 'Disabled User',
            'first_name': 'Disabled',
            'last_name': 'User',
            'email': 'disabled@example.com',
            'status': 'inactive',
            'roles': ['customer'],
          }
        }
      };

      final data = inactiveEnvelope['data'] as Map<String, dynamic>;
      final user = User.fromJson(data['user'] as Map<String, dynamic>);
      expect(user.status, equals('inactive'));
    });
  });
}
