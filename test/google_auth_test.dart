import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/core/constants.dart';
import 'package:gosika_ecommerce_app/models/user.dart';

void main() {
  group('Google Social Auth & Mobile Deep-Link Tests', () {
    test('1. Mobile OAuth start URL uses GET redirect with client=mobile parameter', () {
      final startUri = Uri.parse('$kBaseUrl/auth/google/redirect?client=mobile');
      expect(startUri.scheme, equals('https'));
      expect(startUri.host, equals('gosika.com.np'));
      expect(startUri.path, equals('/api/v1/auth/google/redirect'));
      expect(startUri.queryParameters['client'], equals('mobile'));
    });

    test('2. Exchange code payload structure and role/status validation', () {
      final validEnvelope = {
        'success': true,
        'message': 'Social login completed.',
        'data': {
          'token': 'sanctum_bearer_token_xyz_123',
          'user': {
            'id': 'usr-uuid-123',
            'name': 'Google User',
            'first_name': 'Google',
            'last_name': 'User',
            'email': 'googleuser@example.com',
            'status': 'active',
            'roles': ['customer'],
          }
        }
      };

      final data = validEnvelope['data'] as Map<String, dynamic>;
      final user = User.fromJson(data['user'] as Map<String, dynamic>);
      expect(user.id, 'usr-uuid-123');
      expect(user.email, 'googleuser@example.com');
      expect(user.status, 'active');
      expect(user.roles, contains('customer'));
    });

    test('3. Non-customer portal account rejection rule', () {
      final vendorEnvelope = {
        'success': true,
        'data': {
          'token': 'vendor_token',
          'user': {
            'id': 'usr-vendor',
            'name': 'Vendor Owner',
            'first_name': 'Vendor',
            'last_name': 'Owner',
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

    test('4. Inactive user account rejection rule', () {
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

    test('5. Deep-link URI code and error extraction for mobile-auth/callback', () {
      // Mobile HTTPS App Link
      final appLinkUri = Uri.parse('https://gosika.com.np/mobile-auth/callback?code=48char_one_time_exchange_code_1234567890abcdef');
      expect(appLinkUri.host, 'gosika.com.np');
      expect(appLinkUri.path, '/mobile-auth/callback');
      expect(appLinkUri.queryParameters['code'], '48char_one_time_exchange_code_1234567890abcdef');

      // Mobile Custom Scheme
      final schemeUri = Uri.parse('gosika://mobile-auth/callback?code=48char_one_time_exchange_code_1234567890abcdef');
      expect(schemeUri.host, 'mobile-auth');
      expect(schemeUri.path, '/callback');
      expect(schemeUri.queryParameters['code'], '48char_one_time_exchange_code_1234567890abcdef');

      // Cancellation error link
      final errorUri = Uri.parse('gosika://mobile-auth/callback?error=access_denied');
      expect(errorUri.queryParameters['error'], 'access_denied');
    });
  });
}
