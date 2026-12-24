class FonepayMethod {
  final String method;
  final String product;
  final String label;
  final String currency;
  final bool available;
  final bool mock;

  const FonepayMethod({
    required this.method,
    required this.product,
    required this.label,
    required this.currency,
    required this.available,
    required this.mock,
  });

  factory FonepayMethod.fromJson(Map<String, dynamic> json) => FonepayMethod(
        method: json['method']?.toString() ?? 'fonepay',
        product: json['product']?.toString() ?? '',
        label: json['label']?.toString() ?? 'Fonepay',
        currency: json['currency']?.toString() ?? 'NPR',
        available: json['available'] == true,
        mock: json['mock'] == true,
      );
}

class FonepayPayment {
  final String id;
  final String paymentNumber;
  final String orderId;
  final String amount;
  final String currency;
  final String status;
  final String? prn;
  final String? qrCode;
  final String? checkoutUrl;
  final String? expiresAt;
  final String? providerTransactionId;
  final bool mock;

  const FonepayPayment({
    required this.id,
    required this.paymentNumber,
    required this.orderId,
    required this.amount,
    required this.currency,
    required this.status,
    this.prn,
    this.qrCode,
    this.checkoutUrl,
    this.expiresAt,
    this.providerTransactionId,
    this.mock = false,
  });

  bool get isPaid => status == 'paid';
  bool get isTerminal => [
        'paid', 'failed', 'expired', 'cancelled', 'refunded', 'exception',
      ].contains(status);

  factory FonepayPayment.fromInitiateResponse(Map<String, dynamic> json) {
    final payment = (json['payment'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    return FonepayPayment(
      id: payment['id']?.toString() ?? '',
      paymentNumber: payment['payment_number']?.toString() ?? '',
      orderId: payment['order_id']?.toString() ?? '',
      amount: json['amount']?.toString() ?? payment['amount']?.toString() ?? '',
      currency: json['currency']?.toString() ?? payment['currency']?.toString() ?? 'NPR',
      status: payment['status']?.toString() ?? 'initiated',
      prn: json['prn']?.toString() ?? payment['prn']?.toString(),
      qrCode: json['qr_code']?.toString(),
      checkoutUrl: json['checkout_url']?.toString(),
      expiresAt: json['expires_at']?.toString() ?? payment['expires_at']?.toString(),
      providerTransactionId: payment['provider_transaction_id']?.toString(),
      mock: json['mock'] == true,
    );
  }

  factory FonepayPayment.fromStatusResponse(Map<String, dynamic> json) {
    final payment = (json['payment'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    return FonepayPayment(
      id: payment['id']?.toString() ?? '',
      paymentNumber: payment['payment_number']?.toString() ?? '',
      orderId: payment['order_id']?.toString() ?? '',
      amount: payment['amount']?.toString() ?? '',
      currency: payment['currency']?.toString() ?? 'NPR',
      status: payment['status']?.toString() ?? 'unknown',
      prn: payment['prn']?.toString(),
      qrCode: payment['qr_code']?.toString(),
      checkoutUrl: payment['checkout_url']?.toString(),
      expiresAt: payment['expires_at']?.toString(),
      providerTransactionId: payment['provider_transaction_id']?.toString(),
    );
  }
}
