import 'package:dio/dio.dart';
import '../../../shared/services/api_service.dart';
import '../../reels/data/models/reel_model.dart';
import 'salon_model.dart';

/// Thin wrapper over the salon endpoints.
class SalonApi {
  static Dio get _dio => ApiService.dio;

  // ── Public ──────────────────────────────────────────────────────────────
  static Future<List<Salon>> list(Map<String, dynamic> zoneParams) async {
    final res = await _dio.get('/salons', queryParameters: zoneParams);
    final data = res.data['data'];
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => Salon.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return const [];
  }

  static Future<Salon> getById(String id) async {
    final res = await _dio.get('/salons/$id');
    return Salon.fromJson(Map<String, dynamic>.from(res.data['data']));
  }

  static Future<List<SalonService>> services(String salonId) async {
    final res = await _dio.get('/salons/$salonId/services');
    final data = res.data['data'];
    final list = data is Map ? data['services'] : null;
    if (list is List) {
      return list
          .whereType<Map>()
          .map((e) => SalonService.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return const [];
  }

  /// Aggregated reels + portfolio gallery across the salon's active staff.
  static Future<({List<Reel> reels, List<Map<String, dynamic>> gallery})>
      media(String salonId) async {
    final res = await _dio.get('/salons/$salonId/media');
    final raw = res.data['data'];
    final data = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    final reelsRaw = data['reels'] is List ? data['reels'] as List : const [];
    final galleryRaw = data['gallery'] is List ? data['gallery'] as List : const [];
    return (
      reels: reelsRaw
          .whereType<Map>()
          .map((e) => Reel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      gallery: galleryRaw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
    );
  }

  // ── Owner ───────────────────────────────────────────────────────────────
  static Future<Salon?> mySalon() async {
    try {
      final res = await _dio.get('/salons/mine');
      final data = res.data['data'];
      if (data == null) return null;
      return Salon.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  static Future<Salon> create(Map<String, dynamic> payload) async {
    final res = await _dio.post('/salons', data: payload);
    return Salon.fromJson(Map<String, dynamic>.from(res.data['data']));
  }

  static Future<Salon> update(String id, Map<String, dynamic> payload) async {
    final res = await _dio.put('/salons/$id', data: payload);
    return Salon.fromJson(Map<String, dynamic>.from(res.data['data']));
  }

  static Future<SalonStats> stats(String salonId) async {
    final res = await _dio.get('/salons/$salonId/stats');
    return SalonStats.fromJson(Map<String, dynamic>.from(res.data['data']));
  }

  static Future<List<Map<String, dynamic>>> staff(String salonId) async {
    final res = await _dio.get('/salons/$salonId/staff');
    final data = res.data['data'];
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return const [];
  }

  static Future<void> inviteStaff(String salonId, Map<String, dynamic> payload) async {
    await _dio.post('/salons/$salonId/staff/invite', data: payload);
  }

  static Future<void> approveStaff(String salonId, String professionalId) async {
    await _dio.post('/salons/$salonId/staff/$professionalId/approve');
  }

  static Future<void> removeStaff(String salonId, String professionalId) async {
    await _dio.delete('/salons/$salonId/staff/$professionalId');
  }

  static Future<Map<String, dynamic>> bookings(
    String salonId, {
    int page = 1,
    int limit = 20,
    String? status,
  }) async {
    final res = await _dio.get('/salons/$salonId/bookings', queryParameters: {
      'page': page,
      'limit': limit,
      if (status != null && status.isNotEmpty) 'status': status,
    });
    final data = res.data['data'];
    final bookings = data is List
        ? data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    return {
      'bookings': bookings,
      'total': res.data['meta']?['total'] ?? bookings.length,
    };
  }

  // ── Membership (professional side) ──────────────────────────────────────
  static Future<SalonMembership> membership() async {
    final res = await _dio.get('/salons/me/membership');
    return SalonMembership.fromJson(Map<String, dynamic>.from(res.data['data']));
  }

  static Future<void> respondToInvite(bool accept) async {
    await _dio.post('/salons/me/invites/respond', data: {'accept': accept});
  }

  static Future<void> leave() async {
    await _dio.post('/salons/me/leave');
  }
}
