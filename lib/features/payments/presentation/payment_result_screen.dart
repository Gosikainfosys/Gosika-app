import 'package:flutter/material.dart';
import '../data/payment_model.dart';
import '../widgets/payment_status_widget.dart';

class PaymentResultScreen extends StatelessWidget {
  final FonepayPayment payment;

  const PaymentResultScreen({super.key, required this.payment});

  @override
  Widget build(BuildContext context) {
    final paid = payment.isPaid;
    return Scaffold(
      appBar: AppBar(title: const Text('Payment result')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(paid ? Icons.check_circle : Icons.error_outline,
                  size: 72, color: paid ? Colors.green : Colors.red),
              const SizedBox(height: 16),
              Text(paid ? 'Payment verified' : 'Payment not completed',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 12),
              PaymentStatusWidget(status: payment.status),
              const SizedBox(height: 16),
              Text('NPR ${payment.amount}'),
              if (payment.prn != null) Text('PRN: ${payment.prn}'),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                child: const Text('Back to orders'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
