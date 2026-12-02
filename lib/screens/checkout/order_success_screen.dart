import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../models/order.dart';
import '../../providers/order_provider.dart';

class OrderSuccessScreen extends ConsumerWidget {
  final String orderNumber;
  final String? orderId;
  final String? deliveryOtp;

  const OrderSuccessScreen({
    super.key,
    required this.orderNumber,
    this.orderId,
    this.deliveryOtp,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String? otpToDisplay = deliveryOtp;

    if ((otpToDisplay == null || otpToDisplay.isEmpty) && orderId != null && orderId!.isNotEmpty) {
      final orderAsync = ref.watch(orderDetailProvider(orderId!));
      otpToDisplay = orderAsync.asData?.value.deliveryOtp;
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check_circle_rounded, color: kSuccess, size: 90),
                const SizedBox(height: 24),
                const Text(
                  'Order Placed Successfully!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: kNavy,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Your order #$orderNumber has been received and is being processed.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kMuted, fontSize: 15, height: 1.4),
                ),

                // Delivery OTP Section
                if (otpToDisplay != null && otpToDisplay.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _buildOtpCard(context, otpToDisplay),
                ],

                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryOrange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    onPressed: () => context.go('/orders'),
                    child: const Text('View My Orders', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => context.go('/'),
                    child: const Text('Continue Shopping', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.bold, fontSize: 15)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOtpCard(BuildContext context, String otp) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.blue.shade200, width: 1.5),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.verified_user_rounded, color: Colors.blue.shade800, size: 20),
              const SizedBox(width: 8),
              Text(
                'Delivery Confirmation OTP',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.blue.shade900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade300, width: 1.5),
            ),
            child: Text(
              otp,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                letterSpacing: 6,
                color: Colors.blue,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 16, color: Colors.blue.shade800),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Please keep this OTP code safe. Share it with your delivery person upon package arrival to confirm delivery.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.blue.shade900,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
