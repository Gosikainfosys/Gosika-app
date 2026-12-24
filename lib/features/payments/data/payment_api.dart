import '../../../core/api_client.dart';
import 'payment_model.dart';

/// Thin API client. Laravel is the trusted payment backend; no credentials,
/// secrets or signing keys ever live in the Flutter application.
class PaymentApi {
  final ApiClient _client;

  PaymentApi(this._client);

  Future<List<FonepayMethod>> methods() async {
    final res = await _client.dio.get('/payments/fonepay/methods');
    final data = res.data['data'] ?? res.data;
    final list = (data['methods'] as List<dynamic>?) ?? [];
    return list
        .map((e) => FonepayMethod.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<FonepayPayment> initiate({
    required String orderId,
    required String product,
    String? idempotencyKey,
  }) async {
    final endpoint = product == 'checkout'
        ? '/payments/fonepay/checkout'
        : '/payments/fonepay/dynamic-qr';
    final body = <String, dynamic>{'order_id': orderId};
    if (idempotencyKey != null) body['idempotency_key'] = idempotencyKey;
    final res = await _client.dio.post(endpoint, data: body);
    final data = res.data['data'] ?? res.data;
    return FonepayPayment.fromInitiateResponse(data as Map<String, dynamic>);
  }

  Future<FonepayPayment> status(String paymentId) async {
    final res = await _client.dio.get('/payments/fonepay/$paymentId/status');
    final data = res.data['data'] ?? res.data;
    return FonepayPayment.fromStatusResponse(data as Map<String, dynamic>);
  }

  Future<FonepayPayment> retry(String paymentId) async {
    final res = await _client.dio.post('/payments/fonepay/$paymentId/retry');
    final data = res.data['data'] ?? res.data;
    return FonepayPayment.fromInitiateResponse(data as Map<String, dynamic>);
  }
}
