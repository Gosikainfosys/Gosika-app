import '../core/api_client.dart';
import '../models/order.dart';

class CheckoutService {
  final ApiClient _apiClient;

  CheckoutService(this._apiClient);

  Future<CheckoutSummary> getSummary(List<String> itemIds, {String? couponCode}) async {
    try {
      final response = await _apiClient.dio.get('/checkout/summary', queryParameters: {
        'items': itemIds.join(','),
        if (couponCode != null && couponCode.isNotEmpty) 'coupon_code': couponCode,
      });
      return CheckoutSummary.fromJson(response.data['data'] ?? response.data);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<Map<String, dynamic>> createSession({
    required String shippingAddressId,
    String? billingAddressId,
    required String paymentMethod,
    List<String>? itemIds,
    String? couponCode,
    bool skipAutoCoupon = false,
  }) async {
    try {
      final response = await _apiClient.dio.post('/checkout', data: {
        'shipping_address_id': shippingAddressId,
        'billing_address_id': billingAddressId ?? shippingAddressId,
        'payment_method': paymentMethod,
        if (itemIds != null && itemIds.isNotEmpty) 'item_ids': itemIds,
        if (couponCode != null && couponCode.isNotEmpty) 'coupon_code': couponCode,
        'skip_auto_coupon': skipAutoCoupon,
      });
      return response.data['data'] ?? response.data;
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<Map<String, dynamic>> getSession(String sessionId) async {
    try {
      final response = await _apiClient.dio.get('/checkout/$sessionId');
      return response.data['data'] ?? response.data;
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<Order> placeOrder({
    required String checkoutSessionId,
    String? customerNotes,
  }) async {
    try {
      final response = await _apiClient.dio.post('/orders', data: {
        'checkout_session_id': checkoutSessionId,
        if (customerNotes != null && customerNotes.isNotEmpty) 'customer_notes': customerNotes,
      });
      final data = response.data['data'] ?? response.data;
      return Order.fromJson(data as Map<String, dynamic>);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<({String orderId, String? orderNumber, String? paymentUrl, Map<String, dynamic>? paymentForm})> initiateCheckout({
    required List<String> cartItemIds,
    required String shippingAddressId,
    required String billingAddressId,
    required String paymentMethod,
    String? deliveryInstructions,
    String? couponCode,
  }) async {
    try {
      final sessionData = await createSession(
        shippingAddressId: shippingAddressId,
        billingAddressId: billingAddressId,
        paymentMethod: paymentMethod,
        itemIds: cartItemIds,
        couponCode: couponCode,
      );
      final sessionId = sessionData['id']?.toString() ?? '';
      if (sessionId.isEmpty) {
        throw Exception('Failed to create checkout session');
      }

      final order = await placeOrder(
        checkoutSessionId: sessionId,
        customerNotes: deliveryInstructions,
      );

      String? paymentUrl;
      Map<String, dynamic>? paymentForm;

      if (paymentMethod != 'cod') {
        try {
          final paymentData = await initiatePayment(orderId: order.id, method: paymentMethod);
          paymentUrl = paymentData['payment_url']?.toString();
          if (paymentData['payment_form'] is Map<String, dynamic>) {
            paymentForm = paymentData['payment_form'] as Map<String, dynamic>;
          }
        } catch (_) {}
      }

      return (
        orderId: order.id,
        orderNumber: order.orderNumber,
        paymentUrl: paymentUrl,
        paymentForm: paymentForm,
      );
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<Map<String, dynamic>> initiatePayment({
    required String orderId,
    required String method,
    String? successUrl,
    String? failureUrl,
  }) async {
    try {
      final payload = <String, dynamic>{
        'order_id': orderId,
        'method': method,
      };
      if (successUrl != null && successUrl.isNotEmpty) {
        payload['success_url'] = successUrl;
      }
      if (failureUrl != null && failureUrl.isNotEmpty) {
        payload['failure_url'] = failureUrl;
      }
      final response = await _apiClient.dio.post('/payments/initiate', data: payload);
      return response.data['data'] ?? response.data;
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<Map<String, dynamic>> getPaymentStatus(String paymentId) async {
    try {
      final response = await _apiClient.dio.get('/payments/$paymentId/status');
      return response.data['data'] ?? response.data;
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<Map<String, dynamic>> verifyEsewaByOrder(String orderId) async {
    try {
      final response = await _apiClient.dio.post('/payments/esewa/verify-by-order', data: {
        'order_id': orderId,
      });
      return response.data['data'] ?? response.data;
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<void> verifyEsewa(String data) async {
    try {
      await _apiClient.dio.post('/payments/esewa/callback', data: {'data': data});
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }
}
