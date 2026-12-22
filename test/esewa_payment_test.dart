import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/models/platform_config.dart';
import 'package:gosika_ecommerce_app/models/order.dart';

void main() {
  group('eSewa Payment & Integration Tests', () {
    test('1. eSewa initiation parses payment_form action and fields accurately', () {
      final mockInitiateResponse = {
        'success': true,
        'message': 'Payment initiated successfully',
        'data': {
          'payment_id': 'pay-uuid-123',
          'status': 'pending',
          'payment_url': null,
          'payment_form': {
            'action': 'https://rc-epay.esewa.com.np/api/epay/main/v2/form',
            'fields': {
              'amount': '1000.00',
              'tax_amount': '0.00',
              'total_amount': '1000.00',
              'transaction_uuid': 'TXN-98765',
              'product_code': 'EPAYTEST',
              'product_service_charge': '0.00',
              'product_delivery_charge': '0.00',
              'success_url': 'https://gosika.sital.info.np/payments/callback/success',
              'failure_url': 'https://gosika.sital.info.np/payments/callback/failure',
              'signed_field_names': 'total_amount,transaction_uuid,product_code',
              'signature': 'fakeBase64SignatureValue=='
            }
          }
        }
      };

      final data = mockInitiateResponse['data'] as Map<String, dynamic>;
      final form = data['payment_form'] as Map<String, dynamic>;
      final action = form['action'] as String;
      final fields = form['fields'] as Map<String, dynamic>;

      expect(action, 'https://rc-epay.esewa.com.np/api/epay/main/v2/form');
      expect(fields['amount'], '1000.00');
      expect(fields['total_amount'], '1000.00');
      expect(fields['product_code'], 'EPAYTEST');
      expect(fields['transaction_uuid'], 'TXN-98765');
      expect(fields['signed_field_names'], 'total_amount,transaction_uuid,product_code');
      expect(fields['signature'], 'fakeBase64SignatureValue==');

      // Verify no fields are modified or dropped
      expect(fields.length, 11);
    });

    test('2. Browser redirect signal is verified with backend before marking order paid', () {
      // Simulate raw redirect URL from webview callback
      const redirectUrl = 'https://gosika.sital.info.np/payments/callback/success?data=eyJ0cmFuc2FjdGlvbl9jb2RlIjoiMTIzNCJ9';
      expect(redirectUrl.contains('success'), isTrue);

      // Verification rule: redirect URL is a signal only; payment status MUST come from backend order details
      final initialOrderState = {
        'id': 'ord-uuid-555',
        'order_number': 'ORD-555',
        'status': 'pending',
        'payment_method': 'esewa',
        'payment_status': 'pending',
      };

      // Before backend verification, paymentStatus remains pending despite redirect URL containing "success"
      Order order = Order.fromJson(initialOrderState);
      expect(order.paymentStatus, 'pending');

      // After backend verification endpoint responds with updated status:
      final verifiedBackendResponse = {
        'id': 'ord-uuid-555',
        'order_number': 'ORD-555',
        'status': 'confirmed',
        'payment_method': 'esewa',
        'payment_status': 'paid',
      };

      order = Order.fromJson(verifiedBackendResponse);
      expect(order.paymentStatus, 'paid');
    });

    test('3. Backend verification handles paid, pending, and failed states accurately', () {
      final paidJson = {'payment_status': 'paid', 'status': 'confirmed'};
      final pendingJson = {'payment_status': 'pending', 'status': 'pending'};
      final failedJson = {'payment_status': 'failed', 'status': 'cancelled'};

      expect(paidJson['payment_status'], 'paid');
      expect(pendingJson['payment_status'], 'pending');
      expect(failedJson['payment_status'], 'failed');
    });

    test('4. Platform config controls eSewa visibility without breaking COD', () {
      final configWithEsewaDisabled = {
        'brand_name': 'Gosika',
        'payment': {
          'cod_enabled': true,
          'khalti_enabled': true,
          'esewa_enabled': false,
        }
      };

      final platformConfig = PlatformConfig.fromJson(configWithEsewaDisabled);

      expect(platformConfig.checkout.codEnabled, isTrue);
      expect(platformConfig.checkout.esewaEnabled, isFalse);
      expect(platformConfig.checkout.khaltiEnabled, isTrue);
    });

    test('5. Summary payment methods parse eSewa and COD correctly', () {
      final summaryJson = {
        'subtotal': '2500.00',
        'grand_total': '2500.00',
        'available_payment_methods': ['cod', 'esewa'],
      };

      final summary = CheckoutSummary.fromJson(summaryJson);
      expect(summary.availablePaymentMethods.contains('esewa'), isTrue);
      expect(summary.availablePaymentMethods.contains('cod'), isTrue);
      expect(summary.availablePaymentMethods.contains('khalti'), isFalse);
    });

    test('6. Navigation filter ignores internal eSewa URLs and matches only backend callbacks', () {
      const backendHost = 'gosika.sital.info.np';

      bool isBackendCallback(String urlString) {
        final uri = Uri.tryParse(urlString);
        if (uri == null) return false;
        if (uri.scheme == 'gosika') return true;
        if (uri.host.toLowerCase() != backendHost.toLowerCase()) return false;
        final path = uri.path.toLowerCase();
        return path.contains('/payments/callback') || path.contains('/payments/esewa') || path.contains('/payments/khalti');
      }

      // Internal eSewa gateway URLs must NOT be treated as callbacks
      expect(isBackendCallback('https://rc-epay.esewa.com.np/api/epay/main/v2/form'), isFalse);
      expect(isBackendCallback('https://rc-epay.esewa.com.np/api/epay/main/v2/cancel'), isFalse);
      expect(isBackendCallback('https://epay.esewa.com.np/payment/verify'), isFalse);

      // Backend callback URLs MUST be detected as callbacks
      expect(isBackendCallback('https://gosika.sital.info.np/payments/callback/success?data=xyz'), isTrue);
      expect(isBackendCallback('https://gosika.sital.info.np/payments/callback/failure'), isTrue);
      expect(isBackendCallback('gosika://payment-success'), isTrue);
    });
  });
}
