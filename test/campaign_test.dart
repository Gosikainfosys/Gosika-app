import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/core/constants.dart';
import 'package:gosika_ecommerce_app/models/campaign.dart';
import 'package:gosika_ecommerce_app/screens/home/widgets/promo_banner.dart';

void main() {
  group('Campaign Model & Hero Banner Tests', () {
    test('1. Production campaign response envelope parsing with image resolution', () {
      final json = {
        'id': '5dbc3599-4321-4a83-9b10-63107609babc',
        'title': 'Start Selling on Gosika Marketplace',
        'tagline': 'Your Business, Your Store, Your Growth. Sell Online with Gosika!',
        'description': 'Sell Online with Gosika',
        'image': 'uploads/campaigns/5dbc3599-4321-4a83-9b10-63107609babc.png',
        'image_mobile': null,
        'type': 'promo',
        'target_type': 'all',
        'target_ids': null,
        'discount_type': 'percentage',
        'discount_value': null,
        'min_order_amount': null,
        'status': 'active',
        'sort_order': 1,
        'start_date': '2026-12-01T00:00:00.000000Z',
        'end_date': null
      };

      final campaign = Campaign.fromJson(json);
      expect(campaign.id, '5dbc3599-4321-4a83-9b10-63107609babc');
      expect(campaign.title, 'Start Selling on Gosika Marketplace');
      expect(campaign.status, 'active');
      expect(campaign.discountText, isNull);

      final imageUrl = campaign.getImageUrl(true);
      expect(
        imageUrl,
        '$kSiteOrigin/storage/uploads/campaigns/5dbc3599-4321-4a83-9b10-63107609babc.png',
      );
    });

    test('2. Campaign with discount percentage and mobile image', () {
      final json = {
        'id': 'a64c7e78-fb78-418d-8e7b-5e47d377b973',
        'title': 'Gosika Grand Launch Sale 2026',
        'tagline': 'Your Shopping Destination – Amazing Deals, Every Day!',
        'description': 'Amazing Deals',
        'image': 'uploads/campaigns/a64c7e78-fb78-418d-8e7b-5e47d377b973.jpg',
        'image_mobile': 'uploads/campaigns/a64c7e78-mobile.jpg',
        'type': 'promo',
        'target_type': 'all',
        'target_ids': null,
        'discount_type': 'percentage',
        'discount_value': '10.00',
        'min_order_amount': '500.00',
        'status': 'active',
        'sort_order': 2,
        'start_date': '2026-12-01T00:00:00.000000Z',
        'end_date': null
      };

      final campaign = Campaign.fromJson(json);
      expect(campaign.discountText, 'Up to 10% OFF');
      expect(
        campaign.getImageUrl(true),
        '$kSiteOrigin/storage/uploads/campaigns/a64c7e78-mobile.jpg',
      );
      expect(
        campaign.getImageUrl(false),
        '$kSiteOrigin/storage/uploads/campaigns/a64c7e78-fb78-418d-8e7b-5e47d377b973.jpg',
      );
    });

    testWidgets('3. PromoBanner widget renders campaign content without RenderFlex overflow', (WidgetTester tester) async {
      final campaigns = [
        Campaign(
          id: 'camp-1',
          title: 'Start Selling on Gosika Marketplace with Very Long Campaign Title That Wraps Lines',
          tagline: 'Your Business, Your Store, Your Growth. Sell Online with Gosika! Join thousands of active sellers today.',
          description: 'Description',
          image: 'uploads/campaigns/5dbc3599-4321-4a83-9b10-63107609babc.png',
          imageMobile: '',
          type: 'promo',
          targetType: 'all',
          discountType: 'percentage',
          discountValue: '10.00',
          minOrderAmount: '500.00',
          status: 'active',
          sortOrder: 1,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PromoBanner(campaigns: campaigns),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(find.text('Explore Deals'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('4. PromoBanner shows neutral fallback hero when campaigns are empty', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PromoBanner(campaigns: []),
          ),
        ),
      );

      await tester.pump();
      expect(find.text('Explore Deals'), findsOneWidget);
    });
  });
}
