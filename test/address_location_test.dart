import 'package:flutter_test/flutter_test.dart';
import 'package:gosika_ecommerce_app/models/address.dart';

void main() {
  test(
    'seeded location options keep UUIDs for saving and IDs for cascading',
    () {
      final province = LocationEntity.fromJson({
        'id': 3,
        'uuid': 'province-uuid',
        'name': 'Bagmati Province',
      });

      expect(province.id, 'province-uuid');
      expect(province.databaseId, '3');
      expect(province.name, 'Bagmati Province');
    },
  );

  test('reverse-geocoded areas parse seeded location UUIDs', () {
    final resolved = ReverseGeocodedAddress.fromJson({
      'province': {'uuid': 'province-uuid', 'name': 'Bagmati Province'},
      'district': {'uuid': 'district-uuid', 'name': 'Kathmandu'},
      'municipality': {
        'uuid': 'municipality-uuid',
        'name': 'Kathmandu Metropolitan City',
      },
      'address_line': 'New Baneshwor',
    });

    expect(resolved.province?.id, 'province-uuid');
    expect(resolved.district?.id, 'district-uuid');
    expect(resolved.municipality?.id, 'municipality-uuid');
    expect(resolved.addressLine, 'New Baneshwor');
  });
}
