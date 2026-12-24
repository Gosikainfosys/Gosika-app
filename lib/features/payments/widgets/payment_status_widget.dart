import 'package:flutter/material.dart';

class PaymentStatusWidget extends StatelessWidget {
  final String status;

  const PaymentStatusWidget({super.key, required this.status});

  static const _labels = {
    'created': 'Created',
    'initiated': 'Initiated',
    'pending': 'Waiting for payment',
    'processing': 'Waiting for payment',
    'verification': 'Verifying with Fonepay',
    'verification_pending': 'Verifying with Fonepay',
    'paid': 'Paid',
    'failed': 'Payment failed',
    'expired': 'QR / link expired',
    'cancelled': 'Cancelled',
    'unknown': 'Status unknown',
    'exception': 'Payment issue',
  };

  Color _color(ColorScheme scheme) {
    switch (status) {
      case 'paid':
        return Colors.green;
      case 'failed':
      case 'exception':
        return Colors.red;
      case 'expired':
      case 'cancelled':
        return Colors.orange;
      default:
        return scheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color(Theme.of(context).colorScheme);
    return Chip(
      label: Text(_labels[status] ?? status),
      backgroundColor: color.withValues(alpha: 0.12),
      labelStyle: TextStyle(color: color, fontWeight: FontWeight.w600),
      side: BorderSide(color: color.withValues(alpha: 0.3)),
    );
  }
}
