import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import '../../../../shared/services/api_service.dart';
import '../../../../shared/services/location_service.dart';
import '../../../../shared/providers/location_provider.dart';
import '../../controller/location_controller.dart';
import '../../models/address_model.dart';
import 'location_search_dialog.dart';
import '../../../../shared/theme/colors.dart';

class PickMapScreen extends StatefulWidget {
  final bool fromSignUp;
  final bool fromAddAddress;
  final bool canRoute;
  final String? route;
  final MapController? googleMapController;

  const PickMapScreen({
    super.key,
    required this.fromSignUp,
    required this.fromAddAddress,
    required this.canRoute,
    required this.route,
    this.googleMapController,
  });

  @override
  State<PickMapScreen> createState() => _PickMapScreenState();
}

class _PickMapScreenState extends State<PickMapScreen> {
  final MapController _mapController = MapController();
  LatLng? _cameraCenter;
  late LatLng _initialPosition;
  List<Marker> _servicePointMarkers = [];
  bool _isLoadingServicePoints = false;
  Timer? _positionDebounce;

  @override
  void initState() {
    super.initState();

    if (widget.fromAddAddress) {
      Get.find<LocationController>().setPickData();
    }

    _initialPosition = const LatLng(0, 0);

    // Auto-get current location when screen opens (for signup and main map)
    if (!widget.fromAddAddress) {
      _getCurrentLocationOnLoad();
    }

    // For signup, also ensure location controller has the address
    if (widget.fromSignUp) {
      _ensureLocationLoaded();
    }
  }

  Future<void> _ensureLocationLoaded() async {
    try {
      final locationController = Get.find<LocationController>();
      if (locationController.pickAddress == null ||
          locationController.pickAddress!.isEmpty) {
        await locationController.getCurrentLocation(false);
      }
    } catch (e) {
    }
  }

  Future<void> _loadNearbyServicePoints(LatLng center) async {
    if (_isLoadingServicePoints) return;

    setState(() => _isLoadingServicePoints = true);
    try {
      final response = await ApiService.dio.get(
        '/professionals/service-points',
        queryParameters: {
          'lat': center.latitude,
          'lng': center.longitude,
          'radiusKm': 10,
        },
      );

      final servicePoints =
          (response.data['data'] as List? ?? []).cast<Map<String, dynamic>>();

      if (mounted) {
        setState(() {
          _servicePointMarkers = servicePoints
              .map((sp) {
                final location = sp['location'] as Map<String, dynamic>?;
                if (location == null) return null;

                final point = LatLng(
                  (location['lat'] as num?)?.toDouble() ?? 0,
                  (location['lng'] as num?)?.toDouble() ?? 0,
                );
                return Marker(
                  point: point,
                  width: 44,
                  height: 44,
                  child: GestureDetector(
                    onTap: () => _showServicePointInfo(sp),
                    child: const Icon(
                      Icons.location_on,
                      size: 44,
                      color: Color(0xFF1E88E5),
                    ),
                  ),
                );
              })
              .whereType<Marker>()
              .toList();
        });
      }
    } catch (e) {
      // Silently fail if service points can't be loaded
    } finally {
      if (mounted) setState(() => _isLoadingServicePoints = false);
    }
  }

  void _showServicePointInfo(Map<String, dynamic> servicePoint) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(servicePoint['businessName'] ??
            servicePoint['name'] ??
            'Service Point'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (servicePoint['category'] != null)
              Text('Category: ${servicePoint['category']}'),
            const SizedBox(height: 8),
            if (servicePoint['businessAddress'] != null)
              Text('Address: ${servicePoint['businessAddress']}'),
            const SizedBox(height: 8),
            if (servicePoint['distance'] != null)
              Text(
                  'Distance: ${(servicePoint['distance'] as num).toStringAsFixed(1)} km'),
            const SizedBox(height: 8),
            if (servicePoint['city'] != null || servicePoint['state'] != null)
              Text('Location: ${[
                servicePoint['city'],
                servicePoint['state']
              ].where((e) => e != null).join(', ')}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _getCurrentLocationOnLoad() async {
    try {
      final result = await LocationService.getReliablePosition();
      if (result.ok) {
        final position = result.position!;
        setState(() {
          _initialPosition = LatLng(position.latitude, position.longitude);
        });
        // Load service points after getting location
        _loadNearbyServicePoints(_initialPosition);
      }
    } catch (e) {
      // Keep default position if location fetch fails
    }
  }

  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    _cameraCenter = camera.center;
    if (hasGesture) {
      Get.find<LocationController>().disableButton();
    }
    // Debounce: treat ~600ms of no camera movement as "idle" (equivalent to
    // Google Maps' onCameraIdle) before refreshing zone/address/markers.
    _positionDebounce?.cancel();
    _positionDebounce = Timer(const Duration(milliseconds: 600), () {
      final center = _cameraCenter;
      if (center == null) return;
      Get.find<LocationController>().updatePosition(center, false);
      _loadNearbyServicePoints(center);
    });
  }

  void _onMapReady() {
    if (!widget.fromAddAddress) {
      Get.find<LocationController>()
          .getCurrentLocation(false, mapController: _mapController);
    }
  }

  @override
  void dispose() {
    _positionDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Location'),
        backgroundColor: GlayaColors.berry,
        elevation: 0,
      ),
      body: GetBuilder<LocationController>(
        builder: (locationController) {
          return Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: widget.fromAddAddress
                      ? LatLng(
                          locationController.position.latitude,
                          locationController.position.longitude,
                        )
                      : _initialPosition,
                  initialZoom: 16,
                  minZoom: 0,
                  maxZoom: 16,
                  onPositionChanged: _onPositionChanged,
                  onMapReady: _onMapReady,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.glayatech.glaya',
                  ),
                  MarkerLayer(markers: _servicePointMarkers),
                  const SimpleAttributionWidget(
                    source: Text('OpenStreetMap contributors'),
                  ),
                ],
              ),
              Center(
                  child: !locationController.loading
                      ? Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: [
                              BoxShadow(
                                color: Color(0xFF000000).withValues(alpha: 0.3),
                                spreadRadius: 2,
                                blurRadius: 5,
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.location_on,
                            size: 50,
                            color: GlayaColors.berry,
                          ),
                        )
                      : const CircularProgressIndicator(),
                ),
              Positioned(
                top: 20,
                left: 15,
                right: 15,
                child: InkWell(
                  onTap: () => showDialog(
                    context: context,
                    builder: (context) => LocationSearchDialog(
                      mapController: _mapController,
                    ),
                  ),
                  child: Container(
                    height: 50,
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0xFF000000).withValues(alpha: 0.2),
                          spreadRadius: 1,
                          blurRadius: 3,
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.location_on,
                          size: 25,
                          color: GlayaColors.berry,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            locationController.pickAddress ??
                                'Search location...',
                            style: TextStyle(
                                fontSize: 16,
                                color: GlayaColors.berry,
                                fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Icon(
                          Icons.search,
                          size: 25,
                          color: Colors.grey,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 100,
                right: 15,
                child: FloatingActionButton(
                  mini: true,
                  backgroundColor: Colors.white,
                  onPressed: () => _checkPermission(() {
                    Get.find<LocationController>().getCurrentLocation(false,
                        mapController: _mapController);
                  }),
                  child: Icon(
                    Icons.my_location,
                    color: GlayaColors.berry,
                  ),
                ),
              ),
              Positioned(
                bottom: 20,
                left: 15,
                right: 15,
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: GlayaColors.berry,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: (locationController.buttonDisabled ||
                            locationController.loading)
                        ? null
                        : () {
                            if (locationController.pickPosition.latitude != 0 &&
                                locationController.pickAddress!.isNotEmpty) {
                              if (widget.fromAddAddress) {
                                if (widget.googleMapController != null) {
                                  widget.googleMapController!.move(
                                    LatLng(
                                      locationController
                                          .pickPosition.latitude,
                                      locationController
                                          .pickPosition.longitude,
                                    ),
                                    17,
                                  );
                                  locationController.setAddAddressData();
                                }
                                Navigator.pop(context);
                              } else {
                                AddressModel address = AddressModel(
                                  latitude: locationController
                                      .pickPosition.latitude
                                      .toString(),
                                  longitude: locationController
                                      .pickPosition.longitude
                                      .toString(),
                                  addressType: 'others',
                                  address: locationController.pickAddress,
                                );
                                _saveAddressAndNavigate(address);
                              }
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Please select a location'),
                                ),
                              );
                            }
                          },
                    child: locationController.isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : Text(
                            locationController.inZone
                                ? widget.fromAddAddress
                                    ? 'Pick Address'
                                    : 'Pick Location'
                                : 'Service not available in this area',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _checkPermission(Function onTap) async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You have to allow location permission'),
        ),
      );
    } else if (permission == LocationPermission.deniedForever) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Location Permission'),
          content: const Text(
            'Location permission is permanently denied. Please enable it from app settings.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Geolocator.openAppSettings(),
              child: const Text('Settings'),
            ),
          ],
        ),
      );
    } else {
      onTap();
    }
  }

  void _saveAddressAndNavigate(AddressModel address) async {
    final locationController = Get.find<LocationController>();

    // Get zone data for the selected location
    final response = await locationController.getZone(
      address.latitude!,
      address.longitude!,
      false,
    );

    if (response.isSuccess) {
      address.zoneId = response.zoneIds.isNotEmpty ? response.zoneIds[0] : 0;
      address.zoneIds = [];
      address.zoneIds!.addAll(response.zoneIds);
      address.zoneData = [];
      address.zoneData!.addAll(response.zoneData);

      await locationController.saveUserAddress(address);

      // Sync the Riverpod location provider so zone-scoped content
      // (professionals, services, reels…) refreshes immediately.
      final lat = double.tryParse(address.latitude ?? '');
      final lng = double.tryParse(address.longitude ?? '');
      if (lat != null && lng != null && mounted) {
        try {
          await ProviderScope.containerOf(context, listen: false)
              .read(locationProvider.notifier)
              .setLocation(lat, lng);
        } catch (_) {}
      }

      if (mounted) {
        // Return the picked position + address so callers (edit profile,
        // signup) can display/save it. Existing callers that ignore the
        // result are unaffected.
        Navigator.pop(context, {
          'position': LatLng(
            double.tryParse(address.latitude ?? '') ??
                locationController.pickPosition.latitude,
            double.tryParse(address.longitude ?? '') ??
                locationController.pickPosition.longitude,
          ),
          'address': address.address ?? locationController.pickAddress ?? '',
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location saved successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } else {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.message),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
