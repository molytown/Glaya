import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../services/config_service.dart';
import '../theme/colors.dart';

/// Leading avatar for notification lists.
///
/// Shows a real image when the notification payload carries one
/// (announcement media, booking service image, sender profile photo —
/// resolved server-side into `payload.image`), otherwise falls back to
/// the classic colored circle + type icon.
class NotificationAvatar extends StatelessWidget {
  final Map<String, dynamic> notification;
  final double size;
  final Color? backgroundColor;
  final Color? iconColor;

  const NotificationAvatar({
    super.key,
    required this.notification,
    this.size = 40,
    this.backgroundColor,
    this.iconColor,
  });

  /// Extract an image URL from the notification payload.
  /// Priority: `payload.image` → first image in `payload.media`.
  static String? imageUrlFor(Map<String, dynamic> notification) {
    final raw = notification['payload'];
    Map<String, dynamic>? payload;
    if (raw is Map) {
      payload = Map<String, dynamic>.from(raw);
    } else if (raw is String) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) payload = Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    if (payload == null) return null;

    String? url;
    final image = payload['image'];
    if (image is String && image.isNotEmpty) url = image;

    if (url == null) {
      final media = payload['media'];
      if (media is List) {
        for (final item in media) {
          if (item is Map &&
              item['type'] == 'image' &&
              item['url'] is String &&
              (item['url'] as String).isNotEmpty) {
            url = item['url'] as String;
            break;
          }
        }
      }
    }
    if (url == null) return null;

    // Payload URLs are often relative ('/uploads/...') — CachedNetworkImage
    // needs an absolute URL or the load fails and the icon fallback shows.
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    final resolved = ConfigService().replaceLocalhost(url);
    if (resolved.startsWith('/')) {
      return '${ConfigService().socketUrl}$resolved';
    }
    return resolved;
  }

  /// Sender avatars (chat/message) render circular; content images
  /// (announcements, service photos) render as rounded squares.
  static bool _isCircular(Map<String, dynamic> notification) {
    final type = (notification['type'] as String? ?? '').toLowerCase();
    return type.contains('chat') || type.contains('message');
  }

  IconData _iconForType(String type) {
    final t = type.toLowerCase();
    if (t.contains('booking')) return Icons.calendar_today;
    if (t.contains('payment')) return Icons.payment;
    if (t.contains('chat') || t.contains('message')) {
      return Icons.chat_bubble;
    }
    if (t.contains('announcement')) return Icons.campaign;
    if (t.contains('reel')) return Icons.play_circle;
    if (t.contains('review')) return Icons.star;
    if (t.contains('offer')) return Icons.local_offer;
    if (t.contains('alert')) return Icons.warning;
    if (t.contains('reminder')) return Icons.alarm;
    return Icons.notifications;
  }

  Widget _fallback() {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor ?? GlayaColors.berry,
        shape: BoxShape.circle,
      ),
      child: Icon(
        _iconForType(notification['type'] as String? ?? ''),
        color: iconColor ?? Colors.white,
        size: size * 0.45,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrlFor(notification);
    if (url == null) return _fallback();

    final circular = _isCircular(notification);
    return ClipRRect(
      borderRadius: BorderRadius.circular(circular ? size / 2 : size * 0.28),
      child: SizedBox(
        width: size,
        height: size,
        child: CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          memCacheWidth: (size * 3).round(),
          placeholder: (_, __) => _fallback(),
          errorWidget: (_, __, ___) => _fallback(),
        ),
      ),
    );
  }
}
