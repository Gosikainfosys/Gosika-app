import '../core/api_client.dart';
import '../models/address.dart';

class AddressService {
  final ApiClient _apiClient;

  AddressService(this._apiClient);

  Future<List<CustomerAddress>> getAddresses() async {
    try {
      final response = await _apiClient.dio.get('/customer/addresses');
      final List data = response.data['data'] as List? ?? [];
      return data
          .map((e) => CustomerAddress.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<CustomerAddress> createAddress(Map<String, dynamic> payload) async {
    try {
      final response = await _apiClient.dio.post(
        '/customer/addresses',
        data: payload,
      );
      final data = response.data['data'] ?? response.data;
      return CustomerAddress.fromJson(data as Map<String, dynamic>);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<CustomerAddress> updateAddress(
    String id,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _apiClient.dio.put(
        '/customer/addresses/$id',
        data: payload,
      );
      final data = response.data['data'] ?? response.data;
      return CustomerAddress.fromJson(data as Map<String, dynamic>);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<void> deleteAddress(String id) async {
    try {
      await _apiClient.dio.delete('/customer/addresses/$id');
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<CustomerAddress> setDefaultAddress(String id) async {
    try {
      final response = await _apiClient.dio.put(
        '/customer/addresses/$id/default',
      );
      final data =
          response.data['data']?['address'] ??
          response.data['data'] ??
          response.data;
      return CustomerAddress.fromJson(data as Map<String, dynamic>);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<List<LocationEntity>> getCountries() =>
      _getLocationEntities('/platform/countries');

  Future<List<LocationEntity>> getProvinces() =>
      _getLocationEntities('/platform/provinces');

  Future<List<LocationEntity>> getDistricts([String? provinceId]) =>
      _getLocationEntities(
        '/platform/districts',
        queryParameters: {if (provinceId != null) 'province_id': provinceId},
      );

  Future<List<LocationEntity>> getMunicipalities([String? districtId]) =>
      _getLocationEntities(
        '/platform/municipalities',
        queryParameters: {if (districtId != null) 'district_id': districtId},
      );

  Future<ReverseGeocodedAddress> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async {
    try {
      final response = await _apiClient.dio.get(
        '/platform/reverse-geocode',
        queryParameters: {'lat': latitude, 'lng': longitude},
      );
      final responseData = response.data;
      final data = responseData is Map<String, dynamic>
          ? responseData['data']
          : null;
      if (data is! Map<String, dynamic>) {
        throw const FormatException('Invalid reverse-geocoding response.');
      }
      return ReverseGeocodedAddress.fromJson(data);
    } catch (e) {
      throw Exception(ApiClient.parseError(e));
    }
  }

  Future<List<LocationEntity>> _getLocationEntities(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _apiClient.dio.get(
        path,
        queryParameters: queryParameters,
      );
      final responseData = response.data;
      final data = responseData is Map<String, dynamic>
          ? responseData['data']
          : null;
      if (data is! List) {
        throw const FormatException('Invalid location list response.');
      }
      return data
          .whereType<Map<String, dynamic>>()
          .map(LocationEntity.fromJson)
          .toList();
    } catch (e) {
      throw Exception(ApiClient.parseError(e));
    }
  }
}
