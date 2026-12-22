import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class TrustBanner extends StatelessWidget {
  const TrustBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildTrustCard(
                  icon: Icons.local_shipping_outlined,
                  title: 'Delivery',
                  subtitle: 'Across Nepal',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildTrustCard(
                  icon: Icons.shield_outlined,
                  title: 'Secure Payment',
                  subtitle: '100% Safe',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildTrustCard(
                  icon: Icons.headset_mic_outlined,
                  title: '24/7 Support',
                  subtitle: 'Always Here',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildTrustCard(
                  icon: Icons.autorenew_rounded,
                  title: 'Easy Returns',
                  subtitle: 'Hassle Free',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTrustCard({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.paleOrange,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lightPeach, width: 1.0),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primaryOrange, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: AppColors.darkText,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.secondaryText,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
