import 'package:flutter/material.dart';

import '../../models/notification_model.dart';

class NotificationPresentation {
  final String label;
  final IconData icon;
  final Color color;

  const NotificationPresentation({
    required this.label,
    required this.icon,
    required this.color,
  });

  factory NotificationPresentation.fromNotification(
    NotificationItem notification,
  ) {
    final type = (notification.type ?? '').toLowerCase();
    final title = notification.title.toLowerCase();
    if (type == 'order') {
      return const NotificationPresentation(
        label: 'Order',
        icon: Icons.shopping_bag_rounded,
        color: Color(0xFF2563EB),
      );
    }
    if (type == 'delivery') {
      return const NotificationPresentation(
        label: 'Delivery',
        icon: Icons.local_shipping_rounded,
        color: Color(0xFF7C3AED),
      );
    }
    if (type == 'payment' || type == 'refund') {
      return const NotificationPresentation(
        label: 'Payment',
        icon: Icons.account_balance_wallet_rounded,
        color: Color(0xFF059669),
      );
    }
    if (type == 'return') {
      return const NotificationPresentation(
        label: 'Return',
        icon: Icons.assignment_return_rounded,
        color: Color(0xFF0891B2),
      );
    }
    if (type == 'discount' || type == 'promotion') {
      return const NotificationPresentation(
        label: 'Offer',
        icon: Icons.local_offer_rounded,
        color: Color(0xFFEA580C),
      );
    }
    if (type == 'announcement' || type == 'system') {
      return const NotificationPresentation(
        label: 'Announcement',
        icon: Icons.campaign_rounded,
        color: Color(0xFF4F46E5),
      );
    }
    if (type == 'service') {
      return const NotificationPresentation(
        label: 'Service',
        icon: Icons.support_agent_rounded,
        color: Color(0xFF0F766E),
      );
    }
    if (type == 'maintenance') {
      return const NotificationPresentation(
        label: 'Maintenance',
        icon: Icons.build_circle_rounded,
        color: Color(0xFF9333EA),
      );
    }
    if (type == 'security') {
      return const NotificationPresentation(
        label: 'Security',
        icon: Icons.shield_rounded,
        color: Color(0xFFB91C1C),
      );
    }
    if (title.contains('order')) {
      return const NotificationPresentation(
        label: 'Order',
        icon: Icons.shopping_bag_rounded,
        color: Color(0xFF2563EB),
      );
    }
    if (title.contains('delivery') || title.contains('picked up')) {
      return const NotificationPresentation(
        label: 'Delivery',
        icon: Icons.local_shipping_rounded,
        color: Color(0xFF7C3AED),
      );
    }
    if (title.contains('payment') || title.contains('refund')) {
      return const NotificationPresentation(
        label: 'Payment',
        icon: Icons.account_balance_wallet_rounded,
        color: Color(0xFF059669),
      );
    }
    if (title.contains('return')) {
      return const NotificationPresentation(
        label: 'Return',
        icon: Icons.assignment_return_rounded,
        color: Color(0xFF0891B2),
      );
    }
    if (title.contains('sale') || title.contains('discount')) {
      return const NotificationPresentation(
        label: 'Offer',
        icon: Icons.local_offer_rounded,
        color: Color(0xFFEA580C),
      );
    }
    return const NotificationPresentation(
      label: 'Update',
      icon: Icons.notifications_rounded,
      color: Color(0xFF64748B),
    );
  }
}
