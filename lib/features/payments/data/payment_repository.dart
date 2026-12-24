import 'payment_api.dart';
import 'payment_model.dart';

/// Coordinates payment initiation, authoritative status polling and safe retries.
class PaymentRepository {
  final PaymentApi _api;

  PaymentRepository(this._api);

  Future<List<FonepayMethod>> availableMethods() => _api.methods();

  Future<FonepayPayment> start({
    required String orderId,
    required String product,
  }) =>
      _api.initiate(orderId: orderId, product: product);

  Future<FonepayPayment> refreshStatus(String paymentId) =>
      _api.status(paymentId);

  /// Retry creates a NEW attempt and PRN; never reuses an expired QR.
  Future<FonepayPayment> retry(String paymentId) => _api.retry(paymentId);
}
