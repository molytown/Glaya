import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:dio/dio.dart';
import 'dart:async';
import '../../../../shared/theme/colors.dart';
import '../../../../shared/services/config_service.dart';
import '../../../../shared/services/location_service.dart';
import '../../../../shared/widgets/notification_popup.dart';
import '../../../../shared/providers/notification_provider.dart';
import '../../../../shared/providers/location_provider.dart';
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
  // Stable controller handed to FlutterMap; _mapController stays null until
  // onMapReady because MapController.move() throws before the map renders.
  final MapController _mapControllerInstance = MapController();
  MapController? _mapController;
  final GlobalKey _mapKey = GlobalKey();
  LatLng? _selectedLocation;
  String? _selectedAddress;
  bool _isLoading = true;
  bool _isLocating = false;
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isLocating = true);
    try {
      final locationState = ref.read(locationProvider);
      if (locationState.hasLocation) {
        final latLng = LatLng(locationState.lat!, locationState.lng!);
        setState(() {
          _selectedLocation = latLng;
          _isLoading = false;
        });
        _reverseGeocode(latLng);
        if (_mapController != null) {
          _mapController!.move(latLng, 14);
        }
      } else {
        final result = await LocationService.getReliablePosition();
        if (!result.ok) throw Exception(result.error);
        final position = result.position!;
        final latLng = LatLng(position.latitude, position.longitude);
        setState(() {
          _selectedLocation = latLng;
          _isLoading = false;
        });
        _reverseGeocode(latLng);
        if (_mapController != null) {
          _mapController!.move(latLng, 14);
        }
      }
    } catch (e) {
      setState(() {
        _selectedLocation = const LatLng(3.848, 11.502);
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

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    if (query.trim().length < 3) {
      setState(() => _searchResults = []);
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      _fetchSuggestions(query.trim());
    });
  }

  Future<void> _fetchSuggestions(String query) async {
    try {
      final dio = Dio();
      final response = await dio.get(
        'https://nominatim.openstreetmap.org/search',
        queryParameters: {
          'q': query,
          'format': 'json',
          'limit': 5,
        },
        options: Options(
          headers: kIsWeb ? null : const {'User-Agent': 'Glaya/1.0'},
        ),
      );
      if (!mounted) return;
      if (response.data is List) {
        setState(() {
          _searchResults = (response.data as List)
              .whereType<Map<String, dynamic>>()
              .toList();
        });
      }
    } catch (e) {
      // Silently fail — submit still works
    }
  }

  void _selectSuggestion(Map<String, dynamic> result) {
    final lat = double.tryParse(result['lat'] as String? ?? '');
    final lon = double.tryParse(result['lon'] as String? ?? '');
    if (lat == null || lon == null) return;
    final newLocation = LatLng(lat, lon);
    setState(() {
      _selectedLocation = newLocation;
      _selectedAddress = result['display_name'] as String?;
      _searchResults = [];
      _searchController.clear();
    });
    if (_mapController != null) {
      _mapController!.move(newLocation, 16);
    }
    _reverseGeocode(newLocation);
  }

  Future<void> _searchLocation(String query) async {
    if (query.isEmpty) return;
    setState(() => _searchResults = []);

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
          });
          if (_mapController != null) {
            await _mapController!.move(newLocation, 16);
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
    });
    _reverseGeocode(position);
  }

  void _onMapTap(LatLng position) {
    setState(() {
      _selectedLocation = position;
    });
    _reverseGeocode(position);
  }

  /// Converts a global pointer position to the map's [LatLng] so the pin
  /// marker can be dragged like a Google Maps marker.
  LatLng? _globalToMapLatLng(Offset globalPosition) {
    final controller = _mapController;
    final renderObject = _mapKey.currentContext?.findRenderObject();
    if (controller == null || renderObject is! RenderBox) return null;
    final local = renderObject.globalToLocal(globalPosition);
    final camera = controller.camera;
    return camera.unprojectAtZoom(local + camera.pixelOrigin);
  }

  void _onPinDragUpdate(Offset globalPosition) {
    final latLng = _globalToMapLatLng(globalPosition);
    if (latLng != null) {
      _onMarkerDragged(latLng);
    }
  }

  Future<void> _onUseCurrentLocation() async {
    setState(() => _isLocating = true);
    try {
      final result = await LocationService.getReliablePosition();
      if (!result.ok) {
        if (mounted) {
          final error = result.error ?? 'Failed to get location';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(error),
              action: error.toLowerCase().contains('permission')
                  ? SnackBarAction(
                      label: 'Settings',
                      onPressed: Geolocator.openAppSettings,
                    )
                  : null,
            ),
          );
        }
        return;
      }
      final position = result.position!;
      final latLng = LatLng(position.latitude, position.longitude);
      setState(() {
        _selectedLocation = latLng;
      });
      _reverseGeocode(latLng);
      if (_mapController != null) {
        _mapController!.move(latLng, 14);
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
            KeyedSubtree(
              key: _mapKey,
              child: FlutterMap(
                mapController: _mapControllerInstance,
                options: MapOptions(
                  initialCenter:
                      _selectedLocation ?? const LatLng(3.848, 11.502),
                  initialZoom: 14,
                  onMapReady: () {
                    _mapController = _mapControllerInstance;
                    if (_selectedLocation != null) {
                      _mapController!.move(_selectedLocation!, 14);
                    }
                  },
                  onTap: (_, latLng) => _onMapTap(latLng),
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
                  if (_selectedLocation != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _selectedLocation!,
                          width: 48,
                          height: 48,
                          child: GestureDetector(
                            onPanUpdate: (details) =>
                                _onPinDragUpdate(details.globalPosition),
                            child: Icon(
                              Icons.location_on,
                              size: 48,
                              color: GlayaColors.berry,
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SimpleAttributionWidget(
                    source: Text('OpenStreetMap contributors'),
                  ),
                ],
              ),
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
                      onChanged: _onSearchChanged,
                      onSubmitted: _searchLocation,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Live suggestions while typing (Nominatim, debounced)
          if (_searchResults.isNotEmpty)
            Positioned(
              top: 64,
              right: 12,
              left: 12,
              child: Container(
                constraints: const BoxConstraints(maxHeight: 220),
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
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: _searchResults.length,
                  itemBuilder: (context, index) {
                    final result = _searchResults[index];
                    return ListTile(
                      dense: true,
                      leading: const Icon(Icons.location_on,
                          size: 18, color: Colors.grey),
                      title: Text(
                        result['display_name'] as String? ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                      onTap: () => _selectSuggestion(result),
                    );
                  },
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

          // Map with search bar (flutter_map + OpenStreetMap — works on all
          // platforms including desktop).
          _buildMapWithSearch(),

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
  final MapController _mapControllerInstance = MapController();
  MapController? _mapController;
  LatLng? _selectedLocation;
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();
  String? _selectedAddress;
  Timer? _positionDebounce;
  List<Map<String, dynamic>> _searchResults = [];
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  @override
  void dispose() {
    _positionDebounce?.cancel();
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// Debounced "camera idle" equivalent: reverse-geocode ~600ms after the
  /// map stops moving (Google Maps fired onCameraIdle for this).
  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    setState(() {
      _selectedLocation = camera.center;
    });
    _positionDebounce?.cancel();
    _positionDebounce = Timer(const Duration(milliseconds: 600), () {
      final center = camera.center;
      _getAddressFromCoordinates(center.latitude, center.longitude);
    });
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
        final result = await LocationService.getReliablePosition();
        if (result.ok) {
          final position = result.position!;
          setState(() {
            _selectedLocation = LatLng(position.latitude, position.longitude);
            _isLoading = false;
          });
          await _getAddressFromCoordinates(
              position.latitude, position.longitude);
          return;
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

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    if (query.trim().length < 3) {
      setState(() => _searchResults = []);
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      _fetchSuggestions(query.trim());
    });
  }

  Future<void> _fetchSuggestions(String query) async {
    try {
      final dio = Dio();
      final response = await dio.get(
        'https://nominatim.openstreetmap.org/search',
        queryParameters: {
          'q': query,
          'format': 'json',
          'limit': 5,
        },
        options: Options(
          headers: kIsWeb ? null : const {'User-Agent': 'Glaya/1.0'},
        ),
      );
      if (!mounted) return;
      if (response.data is List) {
        setState(() {
          _searchResults = (response.data as List)
              .whereType<Map<String, dynamic>>()
              .toList();
        });
      }
    } catch (e) {
      // Silently fail — submit still works
    }
  }

  void _selectSuggestion(Map<String, dynamic> result) {
    final lat = double.tryParse(result['lat'] as String? ?? '');
    final lon = double.tryParse(result['lon'] as String? ?? '');
    if (lat == null || lon == null) return;
    final newLocation = LatLng(lat, lon);
    setState(() {
      _selectedLocation = newLocation;
      _selectedAddress = result['display_name'] as String?;
      _searchResults = [];
      _searchController.clear();
    });
    if (_mapController != null) {
      _mapController!.move(newLocation, 16);
    }
    _getAddressFromCoordinates(lat, lon);
  }

  Future<void> _searchLocation(String query) async {
    if (query.isEmpty) return;
    setState(() => _searchResults = []);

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
          await _mapController!.move(newLocation, 16);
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
        FlutterMap(
          mapController: _mapControllerInstance,
          options: MapOptions(
            initialCenter: _selectedLocation!,
            initialZoom: 15,
            onMapReady: () {
              _mapController = _mapControllerInstance;
            },
            onPositionChanged: _onPositionChanged,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.glayatech.glaya',
            ),
            const SimpleAttributionWidget(
              source: Text('OpenStreetMap contributors'),
            ),
          ],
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
                    onChanged: _onSearchChanged,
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
        // Live suggestions while typing (Nominatim, debounced)
        if (_searchResults.isNotEmpty)
          Positioned(
            top: 76,
            left: 15,
            right: 15,
            child: Container(
              constraints: const BoxConstraints(maxHeight: 220),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Color(0xFF000000).withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ListView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: _searchResults.length,
                itemBuilder: (context, index) {
                  final result = _searchResults[index];
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.location_on,
                        size: 18, color: Colors.grey),
                    title: Text(
                      result['display_name'] as String? ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                    onTap: () => _selectSuggestion(result),
                  );
                },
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
