import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api_service.dart';

class LocationService {
  static final Dio _dio = Dio();

  /// Check if location permissions are granted
  static Future<bool> hasLocationPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return false;
    }

    return true;
  }

  /// Get current position
  static Future<Position?> getCurrentPosition() async {
    try {
      if (!await hasLocationPermission()) {
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      return position;
    } catch (e) {
      return null;
    }
  }

  /// Get continuous position updates
  static Stream<Position> getPositionStream({
    LocationAccuracy accuracy = LocationAccuracy.high,
    int distanceFilter = 10,
  }) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: accuracy,
        distanceFilter: distanceFilter,
      ),
    );
  }

  /// Calculate distance between two coordinates in meters
  static double calculateDistance(
    double startLatitude,
    double startLongitude,
    double endLatitude,
    double endLongitude,
  ) {
    return Geolocator.distanceBetween(
      startLatitude,
      startLongitude,
      endLatitude,
      endLongitude,
    );
  }

  /// Calculate distance between two positions in meters
  static double calculateDistanceBetweenPositions(
    Position start,
    Position end,
  ) {
    return calculateDistance(
      start.latitude,
      start.longitude,
      end.latitude,
      end.longitude,
    );
  }

  /// Geocode address to coordinates using OpenStreetMap Nominatim (free)
  static Future<LatLng?> geocodeAddress(String address) async {
    try {
      final response = await _dio.get(
        'https://nominatim.openstreetmap.org/search',
        queryParameters: {
          'q': address,
          'format': 'json',
          'limit': 1,
        },
        options: Options(
          headers: kIsWeb ? null : const {'User-Agent': 'GlayaApp/1.0 (https://glaya.space)'},
        ),
      );

      if (response.statusCode == 200 && response.data is List) {
        final results = response.data as List;
        if (results.isNotEmpty) {
          final lat = double.tryParse(results[0]['lat']?.toString() ?? '');
          final lng = double.tryParse(results[0]['lon']?.toString() ?? '');
          if (lat != null && lng != null) {
            return LatLng(lat, lng);
          }
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Reverse geocode coordinates to address using OpenStreetMap Nominatim (free)
  static Future<String?> reverseGeocode(double lat, double lng) async {
    try {
      final response = await _dio.get(
        'https://nominatim.openstreetmap.org/reverse',
        queryParameters: {
          'lat': lat,
          'lon': lng,
          'format': 'json',
        },
        options: Options(
          headers: kIsWeb ? null : const {'User-Agent': 'GlayaApp/1.0 (https://glaya.space)'},
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final displayName = response.data['display_name'];
        if (displayName != null && displayName.toString().isNotEmpty) {
          return displayName.toString();
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Get default location from backend
  static Future<LatLng?> getDefaultLocation() async {
    try {
      final response = await ApiService.dio.get('/config/location/default');
      final location = response.data['data'];
      if (location != null &&
          location['lat'] != null &&
          location['lng'] != null) {
        return LatLng(location['lat'], location['lng']);
      }
      return null;
    } catch (e) {
      return const LatLng(3.8480, 11.5021); // Default to Douala, Cameroon
    }
  }

  /// Check if a location is within a given radius (in meters)
  static bool isWithinRadius(
    double centerLat,
    double centerLng,
    double targetLat,
    double targetLng,
    double radiusMeters,
  ) {
    final distance = calculateDistance(
      centerLat,
      centerLng,
      targetLat,
      targetLng,
    );
    return distance <= radiusMeters;
  }

  /// Open location in Google Maps app
  static Future<void> openInGoogleMaps(double lat, double lng) async {
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '$lat,$lng',
    });
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// Get directions between two points
  static Future<void> getDirections(
    double startLat,
    double startLng,
    double endLat,
    double endLng,
  ) async {
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'origin': '$startLat,$startLng',
      'destination': '$endLat,$endLng',
    });
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
