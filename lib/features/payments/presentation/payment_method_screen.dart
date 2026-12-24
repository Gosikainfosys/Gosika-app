import 'package:flutter/material.dart';
import '../../../core/api_client.dart';
import '../data/payment_api.dart';
import '../data/payment_model.dart';
import '../data/payment_repository.dart';
import '../widgets/payment_loading_widget.dart';
import 'dynamic_qr_screen.dart';
import 'fonepay_checkout_screen.dart';

/// Entry screen for Fonepay payments. Fetches available products from Laravel.
class PaymentMethodScreen extends StatefulWidget {
  final String orderId;
  final String amount;
  final PaymentRepository? repository;

  const PaymentMethodScreen({
    super.key,
    required this.orderId,
    required this.amount,
    this.repository,
  });

  @override
  State<PaymentMethodScreen> createState() => _PaymentMethodScreenState();
}

class _PaymentMethodScreenState extends State<PaymentMethodScreen> {
  late final PaymentRepository _repo;
  bool _loading = true;
  String? _error;
  List<FonepayMethod> _methods = [];

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? PaymentRepository(PaymentApi(ApiClient()));
    _load();
  }

  Future<void> _load() async {
    try {
      final methods = await _repo.availableMethods();
      if (mounted) setState(() { _methods = methods; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = ApiClient.parseError(e); _loading = false; });
    }
  }

  Future<void> _start(String product) async {
    try {
      final payment = await _repo.start(orderId: widget.orderId, product: product);
      if (!mounted) return;
      if (product == 'checkout') {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => FonepayCheckoutScreen(payment: payment, repository: _repo),
        ));
      } else {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => DynamicQrScreen(payment: payment, repository: _repo),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.parseError(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pay with Fonepay')),
      body: _loading
          ? const PaymentLoadingWidget()
          : _error != null
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_error!),
                ))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text('Order total: NPR ${widget.amount}',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 16),
                    for (final m in _methods)
                      Card(
                        child: ListTile(
                          enabled: m.available,
                          title: Text(m.label),
                          subtitle: Text(m.available
                              ? (m.product == 'dynamic_qr'
                                  ? 'Unique QR code for this order'
                                  : 'Choose a bank or wallet in Fonepay Checkout')
                              : 'Not configured yet'),
                          trailing: m.mock ? const Text('MOCK') : const Icon(Icons.chevron_right),
                          onTap: m.available ? () => _start(m.product) : null,
                        ),
                      ),
                  ],
                ),
    );
  }
}
