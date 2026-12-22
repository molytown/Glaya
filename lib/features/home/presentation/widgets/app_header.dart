import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:dio/dio.dart';
import '../../../../shared/theme/colors.dart';
import '../../../../shared/services/config_service.dart';
import '../../../../shared/widgets/notification_popup.dart';
import '../../../../shared/providers/notification_provider.dart';
import '../../../../shared/providers/location_provider.dart';
import '../../../../shared/utils/platform_utils.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';

class HomeAppHeader extends ConsumerWidget {
  final String? photoUrl;
  final int notificationCount;
  final String locationLabel;

  const HomeAppHeader({
    super.key,
    this.photoUrl,
    this.notificationCount = 3,
    required this.locationLabel,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authNotifierProvider).valueOrNull;
    final isGuest = user == null;
    final unreadCount = ref.watch(notificationCountProvider);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            GlayaColors.surface,
            GlayaColors.vibrantPink.withValues(alpha: 0.03),
          ],
        ),
        border: Border(
          bottom: BorderSide(
            color: GlayaColors.vibrantPink.withValues(alpha: 0.1),
            width: 1,
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
      child: Row(
        children: [
          Image.asset(
            'assets/logo.png',
            height: 56,
            width: 56,
            fit: BoxFit.contain,
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () {
              // Show location picker dialog
              showDialog(
                context: context,
                builder: (context) => const LocationPickerDialog(),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: GlayaColors.vibrantPink.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: GlayaColors.vibrantPink.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.location_on,
                    color: GlayaColors.berry,
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    locationLabel,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: GlayaColors.textPrimary,
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down,
                    size: 16,
                    color: GlayaColors.textPrimary,
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          // Only show notification icon for logged-in users
          if (!isGuest)
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        contentPadding: EdgeInsets.zero,
                        backgroundColor: Colors.transparent,
                        elevation: 0,
                        content: NotificationPopup(
                          onClose: () => Navigator.pop(dialogContext),
                          actionContext: context,
                        ),
                      ),
                    );
                  },
                  icon: Icon(
                    Icons.notifications_outlined,
                    color: GlayaColors.textPrimary,
                    size: 26,
                  ),
                ),
                if (unreadCount > 0)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: GlayaColors.berry,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          unreadCount > 9 ? '9+' : '$unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          if (!isGuest) const SizedBox(width: 8),
          // Show sign in button for guests, profile avatar for logged-in users
          if (isGuest)
            GestureDetector(
              onTap: () => context.push('/login'),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: GlayaColors.berry,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Sign In',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          else
            GestureDetector(
              onTap: () => context.push('/profile'),
              child: CircleAvatar(
                radius: 20,
                backgroundColor: GlayaColors.vibrantPink.withValues(alpha: 0.2),
                backgroundImage: photoUrl != null
                    ? NetworkImage(ConfigService().replaceLocalhost(photoUrl!))
                    : null,
                child: photoUrl == null
                    ? Icon(Icons.person,
                        color: GlayaColors.berry, size: 22)
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}

class LocationPickerDialog extends ConsumerWidget {
  const LocationPickerDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(maxHeight: 600, maxWidth: 400),
        child: const LocationPickerDialogContent(),
      ),
    );
  }
}

class LocationPickerDialogContent extends ConsumerStatefulWidget {
  const LocationPickerDialogContent({super.key});

  @override
  ConsumerState<LocationPickerDialogContent> createState() =>
      _LocationPickerDialogContentState();
}

class _LocationPickerDialogContentState
    extends ConsumerState<LocationPickerDialogContent> {
  GoogleMapController? _mapController;
  LatLng? _selectedLocation;
  String? _selectedAddress;
  bool _isLoading = true;
  bool _isLocating = false;
  final TextEditingController _searchController = TextEditingController();
  Set<Marker> _markers = {};

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Requests location permission when needed. Returns true when the app may
  /// read the device location (whileInUse/always).
  Future<bool> _ensureLocationPermission() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isLocating = true);
    try {
      final locationState = ref.read(locationProvider);
      if (locationState.hasLocation) {
        final latLng = LatLng(locationState.lat!, locationState.lng!);
        setState(() {
          _selectedLocation = latLng;
          _markers = {
            Marker(
              markerId: const MarkerId('selected'),
              position: latLng,
              draggable: true,
              onDragEnd: (position) {
                _onMarkerDragged(position);
              },
            ),
          };
          _isLoading = false;
        });
        _reverseGeocode(latLng);
        if (_mapController != null) {
          _mapController!.animateCamera(CameraUpdate.newLatLngZoom(latLng, 14));
        }
      } else if (await _ensureLocationPermission()) {
        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        final latLng = LatLng(position.latitude, position.longitude);
        setState(() {
          _selectedLocation = latLng;
          _markers = {
            Marker(
              markerId: const MarkerId('selected'),
              position: latLng,
              draggable: true,
              onDragEnd: (position) {
                _onMarkerDragged(position);
              },
            ),
          };
          _isLoading = false;
        });
        _reverseGeocode(latLng);
        if (_mapController != null) {
          _mapController!.animateCamera(CameraUpdate.newLatLngZoom(latLng, 14));
        }
      } else {
        throw Exception('Location permission denied');
      }
    } catch (e) {
      setState(() {
        _selectedLocation = const LatLng(3.848, 11.502);
        _markers = {
          Marker(
            markerId: const MarkerId('selected'),
            position: const LatLng(3.848, 11.502),
            draggable: true,
            onDragEnd: (position) {
              _onMarkerDragged(position);
            },
          ),
        };
        _isLoading = false;
      });
      _reverseGeocode(const LatLng(3.848, 11.502));
    } finally {
      setState(() => _isLocating = false);
    }
  }

  Future<void> _reverseGeocode(LatLng latLng) async {
    try {
      final dio = Dio();
      final response = await dio.get(
        'https://nominatim.openstreetmap.org/reverse',
        queryParameters: {
          'lat': latLng.latitude,
          'lon': latLng.longitude,
          'format': 'json',
        },
        options: Options(
          headers: kIsWeb ? null : const {'User-Agent': 'Glaya/1.0'},
        ),
      );

      if (response.data != null && response.data['address'] != null) {
        final address = response.data['address'] as Map<String, dynamic>;
        final parts = <String>[];

        if (address['road'] != null) parts.add(address['road']);
        if (address['suburb'] != null) parts.add(address['suburb']);
        if (address['neighbourhood'] != null)
          parts.add(address['neighbourhood']);
        if (address['city'] != null ||
            address['town'] != null ||
            address['village'] != null) {
          parts.add(address['city'] ?? address['town'] ?? address['village']);
        }

        if (mounted) {
          setState(() {
            _selectedAddress =
                parts.isNotEmpty ? parts.join(', ') : 'Unknown location';
          });
        }
      }
    } catch (e) {
      // Silently fail
    }
  }

  Future<void> _searchLocation(String query) async {
    if (query.isEmpty) return;

    try {
      final dio = Dio();
      final response = await dio.get(
        'https://nominatim.openstreetmap.org/search',
        queryParameters: {
          'q': query,
          'format': 'json',
          'limit': 1,
        },
        options: Options(
          headers: kIsWeb ? null : const {'User-Agent': 'Glaya/1.0'},
        ),
      );

      if (response.data != null &&
          response.data is List &&
          response.data.isNotEmpty) {
        final result = response.data[0] as Map<String, dynamic>;
        final lat = double.tryParse(result['lat'] as String? ?? '');
        final lon = double.tryParse(result['lon'] as String? ?? '');

        if (lat != null && lon != null) {
          final newLocation = LatLng(lat, lon);
          setState(() {
            _selectedLocation = newLocation;
            _selectedAddress = result['display_name'] as String?;
            _markers = {
              Marker(
                markerId: const MarkerId('selected'),
                position: newLocation,
                draggable: true,
                onDragEnd: (position) {
                  _onMarkerDragged(position);
                },
              ),
            };
          });
          if (_mapController != null) {
            await _mapController!.animateCamera(
              CameraUpdate.newCameraPosition(
                CameraPosition(target: newLocation, zoom: 16),
              ),
            );
          }
          _reverseGeocode(newLocation);
        }
      }
    } catch (e) {
      // Silently fail
    }
  }

  void _onMarkerDragged(LatLng position) {
    setState(() {
      _selectedLocation = position;
      _markers = {
        Marker(
          markerId: const MarkerId('selected'),
          position: position,
          draggable: true,
          onDragEnd: (pos) {
            _onMarkerDragged(pos);
          },
        ),
      };
    });
    _reverseGeocode(position);
  }

  void _onMapTap(LatLng position) {
    setState(() {
      _selectedLocation = position;
      _markers = {
        Marker(
          markerId: const MarkerId('selected'),
          position: position,
          draggable: true,
          onDragEnd: (pos) {
            _onMarkerDragged(pos);
          },
        ),
      };
    });
    _reverseGeocode(position);
  }

  Future<void> _onUseCurrentLocation() async {
    setState(() => _isLocating = true);
    try {
      if (!await _ensureLocationPermission()) {
        throw Exception('Location permission denied');
      }
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      final latLng = LatLng(position.latitude, position.longitude);
      setState(() {
        _selectedLocation = latLng;
        _markers = {
          Marker(
            markerId: const MarkerId('selected'),
            position: latLng,
            draggable: true,
            onDragEnd: (position) {
              _onMarkerDragged(position);
            },
          ),
        };
      });
      _reverseGeocode(latLng);
      if (_mapController != null) {
        _mapController!.animateCamera(CameraUpdate.newLatLngZoom(latLng, 14));
      }
      // Update location provider and close dialog
      await ref.read(locationProvider.notifier).setLocation(
            position.latitude,
            position.longitude,
          );
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to get location: ${e.toString()}')),
        );
      }
    } finally {
      setState(() => _isLocating = false);
    }
  }

  Future<void> _onConfirm() async {
    if (_selectedLocation != null) {
      await ref.read(locationProvider.notifier).setLocation(
            _selectedLocation!.latitude,
            _selectedLocation!.longitude,
          );
      if (mounted) {
        Navigator.pop(context);
      }
    }
  }

  Widget _buildMapWithSearch() {
    return SizedBox(
      height: 350,
      child: Stack(
        children: [
          if (_isLoading)
            const Center(child: CircularProgressIndicator())
          else
            GoogleMap(
              initialCameraPosition: CameraPosition(
                target: _selectedLocation ?? const LatLng(3.848, 11.502),
                zoom: 14,
              ),
              markers: _markers,
              onMapCreated: (controller) {
                _mapController = controller;
                if (_selectedLocation != null) {
                  controller.animateCamera(
                    CameraUpdate.newLatLngZoom(_selectedLocation!, 14),
                  );
                }
              },
              onTap: _onMapTap,
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: true,
            ),
          // Search bar at top
          Positioned(
            top: 12,
            right: 12,
            left: 12,
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF000000).withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.search, color: Colors.grey, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      decoration: const InputDecoration(
                        hintText: 'Search location...',
                        border: InputBorder.none,
                        hintStyle: TextStyle(fontSize: 14),
                        contentPadding: EdgeInsets.zero,
                      ),
                      style: const TextStyle(fontSize: 14, color: Colors.black),
                      onSubmitted: _searchLocation,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Desktop fallback (no Google Maps): GPS button + location search.
  Widget _buildDesktopLocationPanel() {
    return Container(
      height: 350,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.location_on, size: 48, color: GlayaColors.berry),
          const SizedBox(height: 12),
          const Text(
            'Find services near you',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Use your current location or search for a city or area.',
            style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
              children: [
                const Icon(Icons.search, color: Colors.grey, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: const InputDecoration(
                      hintText: 'Search location...',
                      border: InputBorder.none,
                      hintStyle: TextStyle(fontSize: 14),
                      contentPadding: EdgeInsets.zero,
                    ),
                    style: const TextStyle(fontSize: 14, color: Colors.black),
                    onSubmitted: _searchLocation,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _isLocating ? null : _onUseCurrentLocation,
              icon: _isLocating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location, size: 18),
              label: const Text('Use Current Location'),
              style: OutlinedButton.styleFrom(
                foregroundColor: GlayaColors.berry,
                side: BorderSide(color: GlayaColors.berry),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxHeight: 600, maxWidth: 400),
      decoration: BoxDecoration(
        color: GlayaColors.background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
              border: Border(
                bottom: BorderSide(
                  color: GlayaColors.vibrantPink.withValues(alpha: 0.1),
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close, color: GlayaColors.textPrimary),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Set Your Location',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: GlayaColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Map with search bar — Google Maps has no desktop implementation,
          // so macOS/Windows/Linux get a GPS + search fallback panel instead.
          isMapSupportedPlatform
              ? _buildMapWithSearch()
              : _buildDesktopLocationPanel(),

          // Footer with selected address and buttons
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: const Color(0xFFE5E7EB)),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Selected address
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.location_on,
                          size: 16, color: GlayaColors.berry),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _selectedAddress ?? 'Detecting area…',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF1A1A1A),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isLocating ? null : _onUseCurrentLocation,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: BorderSide(color: GlayaColors.berry),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: _isLocating
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(
                                'Use Current Location',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: GlayaColors.berry,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed:
                            _selectedLocation != null ? _onConfirm : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: GlayaColors.berry,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Confirm Location',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MapPickerDialogContent extends ConsumerStatefulWidget {
  const MapPickerDialogContent({super.key});

  @override
  ConsumerState<MapPickerDialogContent> createState() =>
      _MapPickerDialogContentState();
}

class _MapPickerDialogContentState
    extends ConsumerState<MapPickerDialogContent> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: GlayaColors.background,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.arrow_back,
                        color: GlayaColors.textPrimary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Pick Location on Map',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: GlayaColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SimpleMapPicker(
                onLocationSelected: (lat, lng) async {
                  await ref
                      .read(locationProvider.notifier)
                      .setLocation(lat, lng);
                  if (mounted) {
                    Navigator.pop(context); // Close map picker
                    Navigator.pop(context); // Close location picker dialog
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SimpleMapPicker extends ConsumerStatefulWidget {
  final Function(double lat, double lng) onLocationSelected;

  const SimpleMapPicker({
    super.key,
    required this.onLocationSelected,
  });

  @override
  ConsumerState<SimpleMapPicker> createState() => _SimpleMapPickerState();
}

class _SimpleMapPickerState extends ConsumerState<SimpleMapPicker> {
  GoogleMapController? _mapController;
  LatLng? _selectedLocation;
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();
  String? _selectedAddress;

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    try {
      final locationState = ref.read(locationProvider);
      if (locationState.hasLocation) {
        final lat = locationState.lat!;
        final lng = locationState.lng!;
        setState(() {
          _selectedLocation = LatLng(lat, lng);
          _isLoading = false;
        });
        await _getAddressFromCoordinates(lat, lng);
      } else {
        // Try to get current location
        bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (serviceEnabled) {
          LocationPermission permission = await Geolocator.checkPermission();
          if (permission == LocationPermission.denied) {
            permission = await Geolocator.requestPermission();
          }
          if (permission == LocationPermission.whileInUse ||
              permission == LocationPermission.always) {
            final position = await Geolocator.getCurrentPosition(
              desiredAccuracy: LocationAccuracy.high,
            );
            setState(() {
              _selectedLocation = LatLng(position.latitude, position.longitude);
              _isLoading = false;
            });
            await _getAddressFromCoordinates(
                position.latitude, position.longitude);
            return;
          }
        }
        // Fallback to default location
        setState(() {
          _selectedLocation = const LatLng(3.848, 11.502);
          _isLoading = false;
        });
        await _getAddressFromCoordinates(3.848, 11.502);
      }
    } catch (e) {
      setState(() {
        _selectedLocation = const LatLng(3.848, 11.502);
        _isLoading = false;
      });
      await _getAddressFromCoordinates(3.848, 11.502);
    }
  }

  Future<void> _getAddressFromCoordinates(double lat, double lng) async {
    try {
      final dio = Dio();
      final response = await dio.get(
        'https://nominatim.openstreetmap.org/reverse',
        queryParameters: {
          'lat': lat,
          'lon': lng,
          'format': 'json',
        },
        options: Options(
          headers: kIsWeb ? null : const {'User-Agent': 'Glaya/1.0'},
        ),
      );

      if (response.data != null && response.data['address'] != null) {
        final address = response.data['address'] as Map<String, dynamic>;
        final parts = <String>[];

        // Build a readable address
        if (address['road'] != null) parts.add(address['road']);
        if (address['suburb'] != null) parts.add(address['suburb']);
        if (address['neighbourhood'] != null)
          parts.add(address['neighbourhood']);
        if (address['city'] != null ||
            address['town'] != null ||
            address['village'] != null) {
          parts.add(address['city'] ?? address['town'] ?? address['village']);
        }

        if (mounted) {
          setState(() {
            _selectedAddress =
                parts.isNotEmpty ? parts.join(', ') : 'Unknown location';
          });
        }
      }
    } catch (e) {
      // Silently fail on reverse geocoding error
    }
  }

  Future<void> _searchLocation(String query) async {
    if (query.isEmpty) return;

    try {
      final dio = Dio();
      final response = await dio.get(
        'https://nominatim.openstreetmap.org/search',
        queryParameters: {
          'q': query,
          'format': 'json',
          'limit': 1,
        },
        options: Options(
          headers: kIsWeb ? null : const {'User-Agent': 'Glaya/1.0'},
        ),
      );

      if (response.data != null &&
          response.data is List &&
          response.data.isNotEmpty) {
        final result = response.data[0] as Map<String, dynamic>;
        final lat = double.tryParse(result['lat'] as String? ?? '');
        final lon = double.tryParse(result['lon'] as String? ?? '');

        if (lat != null && lon != null && _mapController != null) {
          final newLocation = LatLng(lat, lon);
          setState(() {
            _selectedLocation = newLocation;
            _selectedAddress = result['display_name'] as String?;
          });
          await _mapController!.animateCamera(
            CameraUpdate.newCameraPosition(
              CameraPosition(target: newLocation, zoom: 16),
            ),
          );
        }
      }
    } catch (e) {
      // Silently fail on search error
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _selectedLocation == null) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    return Stack(
      children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(
            target: _selectedLocation!,
            zoom: 15,
          ),
          onMapCreated: (controller) {
            _mapController = controller;
          },
          onCameraMove: (position) {
            setState(() {
              _selectedLocation = position.target;
            });
          },
          onCameraIdle: () {
            if (_selectedLocation != null) {
              _getAddressFromCoordinates(
                  _selectedLocation!.latitude, _selectedLocation!.longitude);
            }
          },
          myLocationEnabled: true,
          myLocationButtonEnabled: false,
          zoomControlsEnabled: true,
        ),
        Center(
          child: Container(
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
          ),
        ),
        Positioned(
          top: 20,
          left: 15,
          right: 15,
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
                  child: TextField(
                    controller: _searchController,
                    decoration: const InputDecoration(
                      hintText: 'Search location...',
                      border: InputBorder.none,
                      hintStyle: TextStyle(fontSize: 16),
                    ),
                    style: const TextStyle(fontSize: 16),
                    onSubmitted: _searchLocation,
                  ),
                ),
                const SizedBox(width: 10),
                IconButton(
                  icon: const Icon(
                    Icons.search,
                    size: 25,
                    color: Colors.grey,
                  ),
                  onPressed: () => _searchLocation(_searchController.text),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          bottom: 20,
          left: 15,
          right: 15,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Color(0xFF000000).withValues(alpha: 0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Selected Location',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF000000),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _selectedAddress ?? 'Loading address...',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  '${_selectedLocation!.latitude.toStringAsFixed(6)}, ${_selectedLocation!.longitude.toStringAsFixed(6)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF000000),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => widget.onLocationSelected(
                      _selectedLocation!.latitude,
                      _selectedLocation!.longitude,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: GlayaColors.berry,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Confirm Location',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 80,
          right: 15,
          child: FloatingActionButton(
            mini: true,
            backgroundColor: Colors.white,
            onPressed: _getCurrentLocation,
            child: Icon(
              Icons.my_location,
              color: GlayaColors.berry,
            ),
          ),
        ),
      ],
    );
  }
}
