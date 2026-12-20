import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

// Colors
const Color kPrimary = Color(0xFFFF5500); // Gosika orange-red
const Color kPrimaryDark = Color(0xFFE04B00);
const Color kNavy = Color(0xFF161D2B);
const Color kInk = Color(0xFF1E293B);
const Color kMuted = Color(0xFF64748B);
const Color kBorder = Color(0xFFE2E8F0);
const Color kBg = Color(0xFFF4F6F9);
const Color kSurface = Color(0xFFFFFFFF);
const Color kSuccess = Color(0xFF10B981);
const Color kWarning = Color(0xFFF59E0B);
const Color kDanger = Color(0xFFEF4444);

// Spacing & Radius
const double kRadius = 10.0;
const double kRadiusLg = 14.0;
const double kRadiusXl = 20.0;
const double kPad = 16.0;

// API Constants
const String kBaseUrl = 'https://gosika.com.np/api/v1';
const String kTokenKey = 'gosika_token';

// Google Authentication Configuration
const String kGoogleWebClientId =
    '962580735721-2lt123pqoi2ovrpuno025bh57d81bk08.apps.googleusercontent.com';
const String kGoogleAndroidClientId =
    '962580735721-lfn2kj4lg00tg8rrtdt6r9k09dshhvab.apps.googleusercontent.com';

// Currency Formatter
String formatNPR(dynamic amount) {
  if (amount == null) return '';
  final str = amount.toString().trim();
  if (str.isEmpty || str == 'null') return '';
  final d = double.tryParse(str);
  if (d == null || d <= 0) return '';
  final format = NumberFormat.currency(
    locale: 'en_NP',
    symbol: 'रु',
    decimalDigits: 2,
  );
  return format.format(d);
}
