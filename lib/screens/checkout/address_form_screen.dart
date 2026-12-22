import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/address.dart';
import '../../providers/address_provider.dart';
import '../../widgets/custom_text_field.dart';

class AddressFormScreen extends ConsumerStatefulWidget {
  final CustomerAddress? address;
  const AddressFormScreen({super.key, this.address});

  @override
  ConsumerState<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends ConsumerState<AddressFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _labelController;
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _address1Controller;
  late TextEditingController _address2Controller;
  late TextEditingController _postalCodeController;
  late TextEditingController _landmarkController;

  String _addressType = 'shipping';
  String? _selectedCountryId;
  String? _selectedProvinceId;
  String? _selectedDistrictId;
  String? _selectedMunicipalityId;
  bool _isDefault = false;
  bool _isSaving = false;
  bool _isLocating = false;
  bool _isResolvingLocation = false;
  bool _isMapReady = false;
  String? _locationError;
  String? _locationStatus;
  double? _latitude;
  double? _longitude;
  final MapController _mapController = MapController();

  List<LocationEntity> _provinces = [];
  List<LocationEntity> _districts = [];
  List<LocationEntity> _municipalities = [];

  bool _isLoadingLocations = true;

  LatLng get _mapPosition {
    if (_latitude == null || _longitude == null) {
      return const LatLng(27.7172, 85.3240);
    }
    return LatLng(_latitude!, _longitude!);
  }

  @override
  void initState() {
    super.initState();
    final addr = widget.address;
    _addressType = addr?.addressType ?? 'shipping';
    _labelController = TextEditingController(text: addr?.label ?? '');
    _nameController = TextEditingController(text: addr?.fullName ?? '');
    _phoneController = TextEditingController(text: addr?.phone ?? '');
    _address1Controller = TextEditingController(text: addr?.addressLine1 ?? '');
    _address2Controller = TextEditingController(text: addr?.addressLine2 ?? '');
    _postalCodeController = TextEditingController(text: addr?.postalCode ?? '');
    _landmarkController = TextEditingController(text: addr?.landmark ?? '');
    _selectedCountryId = addr?.countryId;
    _selectedProvinceId = addr?.provinceId;
    _selectedDistrictId = addr?.districtId;
    _selectedMunicipalityId = addr?.municipalityId;
    _isDefault = addr?.isDefault ?? false;
    _latitude = addr?.latitude;
    _longitude = addr?.longitude;

    _loadInitialLocations();
  }

  @override
  void dispose() {
    _labelController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _address1Controller.dispose();
    _address2Controller.dispose();
    _postalCodeController.dispose();
    _landmarkController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialLocations() async {
    setState(() => _isLoadingLocations = true);
    try {
      final service = ref.read(addressServiceProvider);
      final provinces = await service.getProvinces();
      final province = _findLocationById(provinces, _selectedProvinceId);
      final districts = province == null
          ? <LocationEntity>[]
          : await service.getDistricts(province.databaseId ?? province.id);
      final district = _findLocationById(districts, _selectedDistrictId);
      final municipalities = district == null
          ? <LocationEntity>[]
          : await service.getMunicipalities(district.databaseId ?? district.id);
      final municipality = _findLocationById(
        municipalities,
        _selectedMunicipalityId,
      );

      if (mounted) {
        setState(() {
          _provinces = provinces;
          _districts = districts;
          _municipalities = municipalities;
          _selectedProvinceId = province?.id;
          _selectedDistrictId = district?.id;
          _selectedMunicipalityId = municipality?.id;
          _locationError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _locationError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _isLoadingLocations = false);
    }
  }

  Future<void> _detectCurrentLocation() async {
    if (_isLocating || _isResolvingLocation) return;
    setState(() => _isLocating = true);
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Location permission is required to detect GPS location.',
              ),
              backgroundColor: AppColors.secondaryText,
            ),
          );
        }
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
      await _selectCoordinates(
        position.latitude,
        position.longitude,
        recenterMap: true,
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _locationStatus =
              'Could not detect your location: ${e.toString().replaceFirst('Exception: ', '')}';
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_locationStatus!)));
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _selectCoordinates(
    double latitude,
    double longitude, {
    bool recenterMap = false,
  }) async {
    if (_isResolvingLocation) return;
    final selectedLatitude = double.parse(latitude.toStringAsFixed(6));
    final selectedLongitude = double.parse(longitude.toStringAsFixed(6));
    setState(() {
      _latitude = selectedLatitude;
      _longitude = selectedLongitude;
      _isResolvingLocation = true;
      _locationError = null;
      _locationStatus = 'Resolving seeded address details…';
      _selectedProvinceId = null;
      _selectedDistrictId = null;
      _selectedMunicipalityId = null;
      _districts = [];
      _municipalities = [];
    });

    if (recenterMap && _isMapReady) {
      _mapController.move(
        LatLng(selectedLatitude, selectedLongitude),
        _mapController.camera.zoom,
      );
    }

    try {
      final resolved = await ref
          .read(addressServiceProvider)
          .reverseGeocode(
            latitude: selectedLatitude,
            longitude: selectedLongitude,
          );
      final province = _findLocation(_provinces, resolved.province);
      if (province == null) {
        if (mounted) {
          setState(() {
            _locationStatus = 'Map pin selected. The province could not be matched to the seeded locations; choose it manually.';
          });
          _showLocationDetectedPopup(areasMatched: false);
        }
        return;
      }

      final districts = await ref
          .read(addressServiceProvider)
          .getDistricts(province.databaseId ?? province.id);
      final district = _findLocation(districts, resolved.district);
      final municipalities = district == null
          ? <LocationEntity>[]
          : await ref
                .read(addressServiceProvider)
                .getMunicipalities(district.databaseId ?? district.id);
      final municipality = _findLocation(municipalities, resolved.municipality);

      if (mounted) {
        setState(() {
          _selectedProvinceId = province.id;
          _selectedDistrictId = district?.id;
          _selectedMunicipalityId = municipality?.id;
          _districts = districts;
          _municipalities = municipalities;
          if (resolved.addressLine.trim().isNotEmpty) {
            _address1Controller.text = resolved.addressLine.trim();
          }
          _locationStatus = [
            if (municipality != null) municipality.name,
            if (district != null) district.name,
            province.name,
          ].join(' • ');
          if (district == null || municipality == null) {
            _locationStatus =
                '${_locationStatus!}. Select any unmatched area manually.';
          }
        });
        _showLocationDetectedPopup(
          areasMatched: district != null && municipality != null,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _locationStatus =
              'Map pin saved, but address lookup failed: ${e.toString().replaceFirst('Exception: ', '')}. Select the seeded areas manually.';
        });
      }
    } finally {
      if (mounted) setState(() => _isResolvingLocation = false);
    }
  }

  void _showLocationDetectedPopup({required bool areasMatched}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: areasMatched
              ? Colors.green.shade700
              : AppColors.primaryOrange,
          content: Text(
            areasMatched
                ? 'Location detected successfully. Address details were filled.'
                : 'Location detected. Complete any unmatched address details below.',
          ),
        ),
      );
  }

  LocationEntity? _findLocation(
    List<LocationEntity> options,
    LocationEntity? resolved,
  ) {
    if (resolved == null) return null;
    return _findLocationById(options, resolved.id) ??
        _findLocationByName(options, resolved.name);
  }

  LocationEntity? _findLocationById(List<LocationEntity> options, String? id) {
    if (id == null || id.isEmpty) return null;
    for (final option in options) {
      if (option.id == id) return option;
    }
    return null;
  }

  LocationEntity? _findLocationByName(
    List<LocationEntity> options,
    String? name,
  ) {
    if (name == null || name.trim().isEmpty) return null;
    final normalizedName = name.trim().toLowerCase();
    for (final option in options) {
      if (option.name.trim().toLowerCase() == normalizedName) return option;
    }
    return null;
  }

  Future<void> _onProvinceChanged(String? provinceId) async {
    setState(() {
      _selectedProvinceId = provinceId;
      _selectedDistrictId = null;
      _selectedMunicipalityId = null;
      _districts = [];
      _municipalities = [];
    });

    if (provinceId != null) {
      try {
        final province = _findLocationById(_provinces, provinceId);
        if (province == null) {
          throw Exception('Selected province is no longer available.');
        }
        final districts = await ref
            .read(addressServiceProvider)
            .getDistricts(province.databaseId ?? province.id);
        if (mounted) setState(() => _districts = districts);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
            ),
          );
        }
      }
    }
  }

  Future<void> _onDistrictChanged(String? districtId) async {
    setState(() {
      _selectedDistrictId = districtId;
      _selectedMunicipalityId = null;
      _municipalities = [];
    });

    if (districtId != null) {
      try {
        final district = _findLocationById(_districts, districtId);
        if (district == null) {
          throw Exception('Selected district is no longer available.');
        }
        final municipalities = await ref
            .read(addressServiceProvider)
            .getMunicipalities(district.databaseId ?? district.id);
        if (mounted) setState(() => _municipalities = municipalities);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
            ),
          );
        }
      }
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final payload = {
        'address_type': _addressType,
        'phone': _phoneController.text.trim(),
        'address_line_1': _address1Controller.text.trim(),
        if (_labelController.text.trim().isNotEmpty)
          'label': _labelController.text.trim(),
        if (_nameController.text.trim().isNotEmpty)
          'full_name': _nameController.text.trim(),
        if (_address2Controller.text.trim().isNotEmpty)
          'address_line_2': _address2Controller.text.trim(),
        if (_selectedCountryId != null) 'country_id': _selectedCountryId,
        if (_selectedProvinceId != null) 'province_id': _selectedProvinceId,
        if (_selectedDistrictId != null) 'district_id': _selectedDistrictId,
        if (_selectedMunicipalityId != null)
          'municipality_id': _selectedMunicipalityId,
        if (_postalCodeController.text.trim().isNotEmpty)
          'postal_code': _postalCodeController.text.trim(),
        if (_landmarkController.text.trim().isNotEmpty)
          'landmark': _landmarkController.text.trim(),
        if (_latitude != null && _longitude != null) 'latitude': _latitude,
        if (_latitude != null && _longitude != null) 'longitude': _longitude,
        'is_default': _isDefault,
      };

      if (widget.address != null) {
        await ref
            .read(addressListProvider.notifier)
            .updateAddress(widget.address!.id, payload);
      } else {
        await ref.read(addressListProvider.notifier).addAddress(payload);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Address saved successfully! ✓'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 1),
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save address: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: AppColors.darkText,
            size: 20,
          ),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/addresses');
            }
          },
        ),
        title: Text(
          widget.address != null
              ? 'Edit Delivery Address'
              : 'Add Delivery Address',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.darkText,
            fontSize: 18,
          ),
        ),
      ),
      body: _isLoadingLocations
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryOrange),
            )
          : _locationError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.location_off_outlined,
                      color: AppColors.errorRed,
                      size: 36,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Could not load seeded address locations: $_locationError',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.darkText),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _loadInitialLocations,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recipient Details',
                      style: AppTextStyles.heading3.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.darkText,
                      ),
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      controller: _nameController,
                      label: 'Recipient Full Name (optional)',
                      hint: 'Full name',
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      controller: _phoneController,
                      label: 'Phone Number',
                      hint: '98xxxxxxxx',
                      keyboardType: TextInputType.phone,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Phone number is required';
                        }
                        if (v.trim().length > 20) return 'Max 20 characters';
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),

                    // Interactive Location & GPS Map Detection Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.paleOrange,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.lightPeach,
                          width: 1.0,
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: const BoxDecoration(
                                  color: AppColors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.location_searching_rounded,
                                  color: AppColors.primaryOrange,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Auto-Detect Current GPS Location',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: AppColors.darkText,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Automatically fill address details using your GPS position',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.secondaryText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              height: 220,
                              child: FlutterMap(
                                mapController: _mapController,
                                options: MapOptions(
                                  initialCenter: _mapPosition,
                                  initialZoom: 14,
                                  onMapReady: () => _isMapReady = true,
                                  onTap: (_, point) {
                                    if (!_isLocating && !_isResolvingLocation) {
                                      _selectCoordinates(
                                        point.latitude,
                                        point.longitude,
                                      );
                                    }
                                  },
                                ),
                                children: [
                                  TileLayer(
                                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                    userAgentPackageName: 'com.gosika.app',
                                  ),
                                  MarkerLayer(
                                    markers: [
                                      Marker(
                                        point: _mapPosition,
                                        width: 42,
                                        height: 48,
                                        child: const Icon(
                                          Icons.location_pin,
                                          color: AppColors.primaryOrange,
                                          size: 42,
                                        ),
                                      ),
                                    ],
                                  ),
                                  ExpandableAttributionLayer(
                                    expandedBuilder: (context) => const Text(
                                      '© OpenStreetMap contributors',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (_latitude == null || _longitude == null)
                            const Text(
                              'Tap the map or use GPS to choose your exact delivery point.',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 11,
                              ),
                            )
                          else
                            Text(
                              'Pin: ${_latitude!.toStringAsFixed(5)}, ${_longitude!.toStringAsFixed(5)}',
                              style: const TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 11,
                              ),
                            ),
                          if (_locationStatus != null) ...[
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _locationStatus!,
                                style: TextStyle(
                                  color:
                                      _locationStatus!.contains('failed') ||
                                          _locationStatus!.contains('could not')
                                      ? AppColors.errorRed
                                      : AppColors.secondaryText,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            height: 42,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryOrange,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                elevation: 0,
                              ),
                              onPressed: _isLocating || _isResolvingLocation
                                  ? null
                                  : _detectCurrentLocation,
                              icon: _isLocating
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.my_location_rounded,
                                      size: 18,
                                    ),
                              label: Text(
                                _isLocating
                                    ? 'Detecting Location...'
                                    : _isResolvingLocation
                                    ? 'Resolving Address...'
                                    : 'Use My GPS Location',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    Text(
                      'Manual Address Details',
                      style: AppTextStyles.heading3.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.darkText,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Address Type Choice Chips
                    Row(
                      children: [
                        ChoiceChip(
                          label: const Text('Shipping'),
                          selected: _addressType == 'shipping',
                          selectedColor: AppColors.primaryOrange,
                          labelStyle: TextStyle(
                            color: _addressType == 'shipping'
                                ? Colors.white
                                : AppColors.darkText,
                            fontWeight: FontWeight.bold,
                          ),
                          onSelected: (val) =>
                              setState(() => _addressType = 'shipping'),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Billing'),
                          selected: _addressType == 'billing',
                          selectedColor: AppColors.primaryOrange,
                          labelStyle: TextStyle(
                            color: _addressType == 'billing'
                                ? Colors.white
                                : AppColors.darkText,
                            fontWeight: FontWeight.bold,
                          ),
                          onSelected: (val) =>
                              setState(() => _addressType = 'billing'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    CustomTextField(
                      controller: _labelController,
                      label: 'Address Label (optional)',
                      hint: 'Home, Work, Apartment, etc.',
                    ),
                    const SizedBox(height: 16),

                    // Province Dropdown
                    if (_provinces.isNotEmpty) ...[
                      const Text(
                        'Province',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.darkText,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        value: _selectedProvinceId,
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          fillColor: AppColors.white,
                          filled: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                        ),
                        hint: const Text('Select Province'),
                        items: _provinces
                            .map(
                              (p) => DropdownMenuItem(
                                value: p.id,
                                child: Text(p.name),
                              ),
                            )
                            .toList(),
                        onChanged: _onProvinceChanged,
                      ),
                      const SizedBox(height: 16),
                    ],

                    // District Dropdown
                    if (_districts.isNotEmpty) ...[
                      const Text(
                        'District',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.darkText,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        value: _selectedDistrictId,
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          fillColor: AppColors.white,
                          filled: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                        ),
                        hint: const Text('Select District'),
                        items: _districts
                            .map(
                              (d) => DropdownMenuItem(
                                value: d.id,
                                child: Text(d.name),
                              ),
                            )
                            .toList(),
                        onChanged: _onDistrictChanged,
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Municipality Dropdown
                    if (_municipalities.isNotEmpty) ...[
                      const Text(
                        'Municipality',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.darkText,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        value: _selectedMunicipalityId,
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          fillColor: AppColors.white,
                          filled: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                        ),
                        hint: const Text('Select Municipality'),
                        items: _municipalities
                            .map(
                              (m) => DropdownMenuItem(
                                value: m.id,
                                child: Text(m.name),
                              ),
                            )
                            .toList(),
                        onChanged: (val) =>
                            setState(() => _selectedMunicipalityId = val),
                      ),
                      const SizedBox(height: 16),
                    ],

                    CustomTextField(
                      controller: _address1Controller,
                      label: 'Street Address Line 1',
                      hint: 'House No., Tole, Area Name',
                      validator: (v) {
                        if (v == null || v.trim().isEmpty)
                          return 'Street address is required';
                        if (v.trim().length > 255) return 'Max 255 characters';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      controller: _address2Controller,
                      label: 'Address Line 2 (optional)',
                      hint: 'Apartment, suite, unit',
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      controller: _landmarkController,
                      label: 'Landmark (optional)',
                      hint: 'Near bank, school, park, etc.',
                    ),
                    const SizedBox(height: 16),

                    SwitchListTile(
                      title: const Text(
                        'Set as Default Delivery Address',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkText,
                        ),
                      ),
                      value: _isDefault,
                      onChanged: (val) => setState(() => _isDefault = val),
                      activeColor: AppColors.primaryOrange,
                      contentPadding: EdgeInsets.zero,
                    ),
                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryOrange,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        onPressed: _isSaving ? null : _handleSave,
                        child: _isSaving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Save Address',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
    );
  }
}
