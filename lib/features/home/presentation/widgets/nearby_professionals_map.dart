import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../../discovery/data/professional_model.dart';
import '../../../../shared/providers/location_provider.dart';
import '../../../../shared/theme/colors.dart';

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

  List<Marker> _buildMarkers(double userLat, double userLng) {
    final markers = <Marker>[
      // User location dot (replaces Google Maps' myLocationEnabled layer)
      Marker(
        point: LatLng(userLat, userLng),
        width: 22,
        height: 22,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1E88E5),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 4),
            ],
          ),
        ),
      ),
    ];

    for (final p in widget.professionals) {
      final location = p.location;
      if (location == null ||
          location['lat'] == null ||
          location['lng'] == null) {
        continue;
      }
      final lat = double.tryParse(location['lat'].toString());
      final lng = double.tryParse(location['lng'].toString());
      if (lat == null || lng == null) continue;
      final point = LatLng(lat, lng);
      markers.add(
        Marker(
          point: point,
          width: 52,
          height: 52,
          child: GestureDetector(
            onTap: () => _showProfessionalBottomSheet(p),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: ClipOval(
                child: p.photoUrl != null
                    ? Image.network(
                        p.photoUrl!,
                        width: 52,
                        height: 52,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: Colors.grey[300],
                          child: const Icon(Icons.person, size: 26),
                        ),
                      )
                    : Container(
                        color: Colors.grey[300],
                        child: const Icon(Icons.person, size: 26),
                      ),
              ),
            ),
          ),
        ),
      );
    }
    return markers;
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

    final mapWidget = FlutterMap(
      options: MapOptions(
        initialCenter: LatLng(userLat, userLng),
        initialZoom: 12,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.glayatech.glaya',
        ),
        MarkerLayer(markers: _buildMarkers(userLat, userLng)),
        const SimpleAttributionWidget(
          source: Text('OpenStreetMap contributors'),
        ),
      ],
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

}
