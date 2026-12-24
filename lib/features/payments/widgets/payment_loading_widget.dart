import 'package:flutter/material.dart';

class PaymentLoadingWidget extends StatelessWidget {
  final String message;

  const PaymentLoadingWidget({
    super.key,
    this.message = 'Contacting Laravel payment service…',
  });

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(message),
          ],
        ),
      );
}
