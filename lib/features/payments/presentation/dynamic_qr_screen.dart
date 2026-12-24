import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../core/api_client.dart';
import '../data/payment_model.dart';
import '../data/payment_repository.dart';
import '../widgets/payment_status_widget.dart';
import 'payment_result_screen.dart';

/// Displays the QR returned by Laravel and polls Laravel for authoritative status.
class DynamicQrScreen extends StatefulWidget {
  final FonepayPayment payment;
  final PaymentRepository repository;

  const DynamicQrScreen({
    super.key,
    required this.payment,
    required this.repository,
  });

  @override
  State<DynamicQrScreen> createState() => _DynamicQrScreenState();
}

class _DynamicQrScreenState extends State<DynamicQrScreen> {
  late FonepayPayment _payment;
  String? _error;
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    _payment = widget.payment;
    _poll();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Timer? _timer;

  Future<void> _poll() async {
    _timer?.cancel();
    if (_payment.isTerminal) return;
    _timer = Timer.periodic(const Duration(seconds: 5), (_) async {
      try {
        final fresh = await widget.repository.refreshStatus(_payment.id);
        if (!mounted) return;
        setState(() { _payment = fresh; _error = null; });
        if (fresh.isPaid) {
          _timer?.cancel();
          if (mounted) {
            Navigator.of(context).pushReplacement(MaterialPageRoute(
              builder: (_) => PaymentResultScreen(payment: fresh),
            ));
          }
        } else if (fresh.isTerminal) {
          _timer?.cancel();
        }
      } catch (_) {
        // Network interruption is not proof of failure; keep polling.
        if (mounted) setState(() => _error = 'Status refresh interrupted. Retrying…');
      }
    });
  }

  Future<void> _retry() async {
    setState(() => _retrying = true);
    try {
      final fresh = await widget.repository.retry(_payment.id);
      if (mounted) {
        setState(() { _payment = fresh; _error = null; _retrying = false; });
        _poll();
      }
    } catch (e) {
      if (mounted) {
        setState(() { _retrying = false; _error = ApiClient.parseError(e); });
      }
    }
  }

  Widget _buildQr(String? qr) {
    if (qr == null || qr.isEmpty) return const Text('Preparing QR code…');
    if (qr.startsWith('data:image')) {
      final comma = qr.indexOf(',');
      if (comma > 0) {
        final bytes = Uint8List.fromList(base64Decode(qr.substring(comma + 1)));
        return Image.memory(bytes, width: 220, height: 220, fit: BoxFit.contain);
      }
    }
    return Image.network(qr, width: 220, height: 220, fit: BoxFit.contain);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fonepay Dynamic QR')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(child: PaymentStatusWidget(status: _payment.status)),
          const SizedBox(height: 20),
          Center(child: _buildQr(_payment.qrCode)),
          const SizedBox(height: 16),
          Text('Amount: NPR ${_payment.amount}', textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text('Reference: ${_payment.prn ?? '-'}', textAlign: TextAlign.center),
          if (_payment.expiresAt != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Expires: ${_payment.expiresAt}', textAlign: TextAlign.center),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.orange)),
            ),
          if (['expired', 'failed', 'cancelled'].contains(_payment.status)) ...[
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _retrying ? null : _retry,
              icon: const Icon(Icons.refresh),
              label: Text(_retrying ? 'Creating new attempt…' : 'Create a new QR'),
            ),
          ],
        ],
      ),
    );
  }
}
