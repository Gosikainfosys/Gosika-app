import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/models/campaign.dart';

void main() {
  group('Campaign Model & Hero Tests', () {
    test('1. Campaign parsing from JSON with image_mobile and relative paths', () {
      final json = {
        'id': 'camp-1',
        'title': 'Summer Sale',
        'tagline': 'Up to 50% off',
        'description': 'Summer collection',
        'image': '/storage/campaigns/desktop.jpg',
        'image_mobile': '/storage/campaigns/mobile.jpg',
        'type': 'discount',
        'discount_type': 'percentage',
        'discount_value': '50',
        'status': 'active',
        'sort_order': 1,
        'start_date': '2026-12-01T00:00:00.000000Z',
        'end_date': '2026-12-31T23:59:59.000000Z',
      };

      final campaign = Campaign.fromJson(json);
      expect(campaign.id, 'camp-1');
      expect(campaign.title, 'Summer Sale');
      expect(campaign.imageMobile, '/storage/campaigns/mobile.jpg');
      expect(campaign.discountText, 'Up to 50% OFF');

      final mobileUrl = campaign.getImageUrl(true);
      expect(mobileUrl, contains('/storage/campaigns/mobile.jpg'));

      final desktopUrl = campaign.getImageUrl(false);
      expect(desktopUrl, contains('/storage/campaigns/desktop.jpg'));
    });

    test('2. Campaign absolute URL preservation and mobile fallback when image_mobile is missing', () {
      final json = {
        'id': 'camp-2',
        'title': 'Winter Promo',
        'tagline': 'Save big',
        'description': 'Winter',
        'image': 'https://example.com/images/winter.jpg',
        'image_mobile': '',
        'type': 'promotion',
        'discount_type': 'fixed',
        'discount_value': '500',
        'status': 'active',
        'sort_order': 2,
        'start_date': '2026-12-01T00:00:00.000000Z',
        'end_date': '2026-12-31T23:59:59.000000Z',
      };

      final campaign = Campaign.fromJson(json);
      expect(campaign.getImageUrl(true), 'https://example.com/images/winter.jpg');
      expect(campaign.discountText, 'Save NPR 500');
    });
  });
}
