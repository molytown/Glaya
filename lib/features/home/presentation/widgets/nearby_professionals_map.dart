import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../discovery/data/professional_model.dart';
import '../../../../shared/providers/location_provider.dart';
import '../../../../shared/theme/colors.dart';
import '../../../../shared/utils/marker_icon_helper.dart';
import '../../../../shared/utils/platform_utils.dart';

class NearbyProfessionalsMap extends ConsumerStatefulWidget {
  final List<ProfessionalModel> professionals;
  final bool isFullScreen;

  const NearbyProfessionalsMap({
    super.key,
    required this.professionals,
    this.isFullScreen = false,
  });

  @override
  ConsumerState<NearbyProfessionalsMap> createState() =>
      _NearbyProfessionalsMapState();
}

class _NearbyProfessionalsMapState
    extends ConsumerState<NearbyProfessionalsMap> {
  GoogleMapController? _mapController;
  Set<Marker> _markers = {};

  @override
  void initState() {
    super.initState();
    _initializeMarkers();
  }

  @override
  void didUpdateWidget(NearbyProfessionalsMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.professionals != widget.professionals) {
      _initializeMarkers();
    }
  }

  Future<void> _initializeMarkers() async {
    final locationState = ref.read(locationProvider);
    double userLat;
    double userLng;

    if (locationState.hasLocation) {
      userLat = locationState.lat!;
      userLng = locationState.lng!;
    } else {
      // Fallback to Douala, Cameroon
      userLat = 3.8480;
      userLng = 11.5021;
    }


    final professionalsWithLocation = widget.professionals
        .where((p) =>
            p.location != null &&
            p.location!['lat'] != null &&
            p.location!['lng'] != null)
        .toList();


    final markers = (await Future.wait(professionalsWithLocation.map((p) async {
      final icon = await MarkerIconHelper.getIcon(p.photoUrl, name: p.name);
      return Marker(
        markerId: MarkerId(p.id),
        position: LatLng(p.location!['lat'], p.location!['lng']),
        icon: icon ?? BitmapDescriptor.defaultMarker,
        infoWindow: InfoWindow(
          title: p.businessName ?? p.name,
          snippet:
              'Rating: ${p.avgRating?.toStringAsFixed(1) ?? 'N/A'} (${p.totalReviews} reviews)',
          onTap: () {
            context.push('/professional/${p.id}');
          },
        ),
      );
    })))
        .toSet();

    if (!mounted) return;
    setState(() {
      _markers = markers;
    });

  }

  void _showProfessionalBottomSheet(ProfessionalModel professional) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: professional.photoUrl != null
                      ? Image.network(
                          cacheWidth: 1000,
                          professional.photoUrl!,
                          width: 60,
                          height: 60,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              width: 60,
                              height: 60,
                              color: Colors.grey[300],
                              child: const Icon(Icons.person, size: 30),
                            );
                          },
                        )
                      : Container(
                          width: 60,
                          height: 60,
                          color: Colors.grey[300],
                          child: const Icon(Icons.person, size: 30),
                        ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        professional.businessName ?? professional.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber, size: 16),
                          const SizedBox(width: 4),
                          Text(
                            professional.avgRating?.toStringAsFixed(1) ?? 'N/A',
                            style: const TextStyle(fontSize: 14),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '(${professional.totalReviews} reviews)',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  context.push('/professional/${professional.id}');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: GlayaColors.berry,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'View Profile',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locationState = ref.watch(locationProvider);
    double userLat;
    double userLng;

    if (locationState.hasLocation) {
      userLat = locationState.lat!;
      userLng = locationState.lng!;
    } else {
      // Fallback to Douala, Cameroon
      userLat = 3.8480;
      userLng = 11.5021;
    }

    // Google Maps has no desktop implementation — show a tappable list of
    // nearby professionals instead of a broken map on macOS/Windows/Linux.
    if (!isMapSupportedPlatform) {
      return _buildDesktopFallback(context);
    }

    final mapWidget = GoogleMap(
      initialCameraPosition: CameraPosition(
        target: LatLng(userLat, userLng),
        zoom: 12,
      ),
      markers: _markers,
      onMapCreated: (controller) {
        _mapController = controller;
      },
      myLocationEnabled: true,
      myLocationButtonEnabled: true,
      zoomControlsEnabled: true,
      compassEnabled: false,
      mapToolbarEnabled: false,
    );

    if (widget.isFullScreen) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Nearby Professionals'),
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF000000),
          elevation: 0,
        ),
        body: mapWidget,
      );
    }

    return SizedBox(
      height: 200,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: mapWidget,
      ),
    );
  }

  /// Desktop fallback: horizontal (home) or vertical (full screen) list of
  /// nearby professionals that opens the same detail sheet as map markers.
  Widget _buildDesktopFallback(BuildContext context) {
    final pros = widget.professionals
        .where((p) =>
            p.location != null &&
            p.location!['lat'] != null &&
            p.location!['lng'] != null)
        .toList();

    final content = pros.isEmpty
        ? const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No nearby professionals with a location yet.'),
            ),
          )
        : ListView.separated(
            scrollDirection:
                widget.isFullScreen ? Axis.vertical : Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            itemCount: pros.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final p = pros[index];
              return InkWell(
                onTap: () => _showProfessionalBottomSheet(p),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 170,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEEEEEE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: p.photoUrl != null
                                ? Image.network(
                                    p.photoUrl!,
                                    width: 36,
                                    height: 36,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      width: 36,
                                      height: 36,
                                      color: Colors.grey[300],
                                      child: const Icon(Icons.person,
                                          size: 20),
                                    ),
                                  )
                                : Container(
                                    width: 36,
                                    height: 36,
                                    color: Colors.grey[300],
                                    child: const Icon(Icons.person, size: 20),
                                  ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              p.businessName ?? p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.star,
                              color: Colors.amber, size: 14),
                          const SizedBox(width: 4),
                          Text(
                            p.avgRating?.toStringAsFixed(1) ?? 'N/A',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '(${p.totalReviews})',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );

    if (widget.isFullScreen) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Nearby Professionals'),
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF000000),
          elevation: 0,
        ),
        body: content,
      );
    }

    return SizedBox(height: 200, child: content);
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }
}
