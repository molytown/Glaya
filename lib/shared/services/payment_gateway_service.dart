import 'package:dio/dio.dart';

import 'api_service.dart';

/// A configured payment gateway as reported by the backend.
class PaymentGateway {
  final String key;
  final String mode;
  final String title;
  final String? logo;

  const PaymentGateway({
    required this.key,
    required this.mode,
    required this.title,
    this.logo,
  });

  factory PaymentGateway.fromJson(Map<String, dynamic> json) => PaymentGateway(
        key: (json['key'] ?? json['key_name'] ?? '').toString(),
        mode: (json['mode'] ?? 'test').toString(),
        title: (json['title'] ?? json['key'] ?? 'Payment').toString(),
        logo: json['logo']?.toString(),
      );
}

/// Resolves which payment gateway applies for a context. The backend decides
/// per-zone (booking's service zone, or coordinates), so gateway changes made
/// in the admin panel take effect without an app update.
class PaymentGatewayService {
  /// Returns the resolved gateway key plus all configured gateways.
  /// Pass [bookingId] for booking payments; pass [lat]/[lng] otherwise.
  static Future<({String gateway, List<PaymentGateway> gateways})>
      resolve({String? bookingId, double? lat, double? lng}) async {
    try {
      final res = await ApiService.dio.get('/payments/gateway', queryParameters: {
        if (bookingId != null && bookingId.isNotEmpty) 'bookingId': bookingId,
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
      });
      final data = res.data['data'] as Map<String, dynamic>? ?? {};
      final gateway = (data['gateway'] ?? 'pawapay').toString();
      final list = (data['gateways'] as List? ?? [])
          .whereType<Map>()
          .map((g) => PaymentGateway.fromJson(Map<String, dynamic>.from(g)))
          .where((g) => g.key.isNotEmpty)
          .toList();
      return (gateway: gateway, gateways: list);
    } on DioException {
      // Offline/endpoint missing — fall back to pawapay, the only live gateway.
      return (gateway: 'pawapay', gateways: const <PaymentGateway>[]);
    }
  }

  /// Providers supported by Pawapay per currency (mobile-money networks).
  static List<Map<String, String>> providersForCurrency(String currency) {
    switch (currency.toUpperCase()) {
      case 'XAF':
        return const [
          {'value': 'MTN_MOMO_CMR', 'label': 'MTN Mobile Money'},
          {'value': 'ORANGE_CMR', 'label': 'Orange Money'},
        ];
      case 'XOF':
        return const [
          {'value': 'ORANGE_SEN', 'label': 'Orange Money (Senegal)'},
          {'value': 'FREE_SEN', 'label': 'Free Money (Senegal)'},
          {'value': 'MTN_MOMO_CIV', 'label': "MTN Mobile Money (Côte d'Ivoire)"},
          {'value': 'ORANGE_CIV', 'label': "Orange Money (Côte d'Ivoire)"},
          {'value': 'MTN_MOMO_BEN', 'label': 'MTN Mobile Money (Bénin)'},
        ];
      case 'GHS':
        return const [
          {'value': 'MTN_MOMO_GHA', 'label': 'MTN Mobile Money'},
          {'value': 'VODAFONE_GHA', 'label': 'Vodafone Cash'},
          {'value': 'AIRTELTIGO_GHA', 'label': 'AirtelTigo Money'},
        ];
      case 'KES':
        return const [
          {'value': 'MPESA_KEN', 'label': 'M-Pesa'},
        ];
      case 'RWF':
        return const [
          {'value': 'MTN_MOMO_RWA', 'label': 'MTN Mobile Money'},
          {'value': 'AIRTEL_RWA', 'label': 'Airtel Money'},
        ];
      case 'TZS':
        return const [
          {'value': 'VODACOM_TZA', 'label': 'M-Pesa (Vodacom)'},
          {'value': 'AIRTEL_TZA', 'label': 'Airtel Money'},
          {'value': 'TIGO_TZA', 'label': 'Tigo Pesa'},
          {'value': 'HALOTEL_TZA', 'label': 'Halo Pesa'},
        ];
      case 'UGX':
        return const [
          {'value': 'MTN_MOMO_UGA', 'label': 'MTN Mobile Money'},
          {'value': 'AIRTEL_OAPI_UGA', 'label': 'Airtel Money'},
        ];
      case 'ZMW':
        return const [
          {'value': 'MTN_MOMO_ZMB', 'label': 'MTN Mobile Money'},
          {'value': 'AIRTEL_OAPI_ZMB', 'label': 'Airtel Money'},
        ];
      case 'CDF':
        return const [
          {'value': 'ORANGE_COD', 'label': 'Orange Money'},
          {'value': 'VODACOM_MPESA_COD', 'label': 'Vodacom M-Pesa'},
        ];
      default:
        return const [
          {'value': 'MTN_MOMO_CMR', 'label': 'MTN Mobile Money'},
          {'value': 'ORANGE_CMR', 'label': 'Orange Money'},
        ];
    }
  }
}
