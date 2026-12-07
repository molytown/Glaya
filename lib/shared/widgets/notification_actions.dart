import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/reels/data/models/reel_model.dart';
import '../../features/reels/presentation/reel_screen.dart';
import '../services/api_service.dart';
import '../services/config_service.dart';
import 'announcement_detail.dart';
import 'booking_chat_dialog.dart';
import 'booking_detail_slide_out.dart';

/// Parses a notification payload that may be a Map or a JSON-encoded String.
Map<String, dynamic>? notificationPayload(Map<String, dynamic> notification) {
  final payload = notification['payload'];
  if (payload is Map) return payload.cast<String, dynamic>();
  if (payload is String && payload.isNotEmpty) {
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) return decoded.cast<String, dynamic>();
    } catch (_) {}
  }
  return null;
}

/// Opens the screen/dialog a notification points to.
///
/// Handles: booking detail slide-out, booking chat dialog, reel viewer,
/// portfolio album, support chat, and ambassador pages. Returns true when a
/// target was opened. Chat-bubble restore is the caller's responsibility.
Future<bool> openNotificationTarget(
  BuildContext context,
  Map<String, dynamic> notification,
) async {
  try {
    final payload = notificationPayload(notification);
    final type = (notification['type'] as String? ?? '').toLowerCase();
    final title = (notification['title'] ?? '').toString();
    final body = (notification['body'] ??
            notification['message'] ??
            notification['content'] ??
            '')
        .toString();
    final text = '$title $body'.toLowerCase();
    final isChat = type.contains('chat') || type.contains('message');

    final reelId = payload?['reelId'] as String?;
    final albumId = payload?['albumId']?.toString();
    final bookingId = payload?['bookingId'] as String?;
    final announcementId = payload?['announcementId']?.toString();
    final isAnnouncement = type == 'announcement' ||
        (announcementId != null && announcementId.isNotEmpty);

    if (isAnnouncement) {
      // Old notifications may have a null payload — recover the announcement
      // by matching the notification title against sent announcements.
      String? aid =
          (announcementId != null && announcementId.isNotEmpty)
              ? announcementId
              : await _matchAnnouncementId(title);
      if (aid != null && aid.isNotEmpty && context.mounted) {
        await showAnnouncementDetail(
          context,
          aid,
          notificationId: notification['id']?.toString(),
        );
      } else if (context.mounted) {
        context.push('/notifications');
      }
      return true;
    }
    if (reelId != null && reelId.isNotEmpty) {
      await _openReel(context, reelId);
      return true;
    }
    if (albumId != null && albumId.isNotEmpty) {
      if (context.mounted) context.push('/portfolio?albumId=$albumId');
      return true;
    }
    if (bookingId != null && bookingId.isNotEmpty) {
      if (isChat) {
        await showBookingChatDialog(context, bookingId);
      } else {
        await openBookingDetails(context, bookingId);
      }
      return true;
    }
    if (isChat) {
      // Support-chat notifications legitimately have no bookingId.
      final hasSender = payload?['senderId'] != null;
      if (context.mounted) {
        context.push(hasSender ? '/support/chat' : '/chat/list');
      }
      return true;
    }
    // Ambassador-related notifications (commission, payout, referral, wallet)
    // ambassadorPayout/ambassadorId/commissionId mark ambassador payouts —
    // a bare payoutId is a professional wallet withdrawal → /wallet.
    if (payload != null &&
        (payload['ambassadorPayout'] == true ||
            payload['commissionId'] != null ||
            payload['ambassadorId'] != null)) {
      if (context.mounted) context.push('/ambassador');
      return true;
    }

    // ── Fallbacks for notifications with missing/null payloads ──────────
    if (await _openFallbackTarget(context, type, text)) return true;
    debugPrint('[NotifTap] no target matched — dead tap');
    return false;
  } catch (e, st) {
    debugPrint('[NotifTap] ERROR: $e\n$st');
    return false;
  }
}

/// Matches a notification title to a sent announcement so legacy
/// notifications (null payload) can still open the announcement detail.
Future<String?> _matchAnnouncementId(String title) async {
  final t = title.trim().toLowerCase();
  if (t.isEmpty) return null;
  try {
    final res = await ApiService.dio.get('/notifications/announcements');
    final data = res.data;
    if (data is! Map || data['success'] != true) return null;
    final items = (data['data'] as List?) ?? const [];
    // Exact title match first, then contains-match.
    for (final pass in [true, false]) {
      for (final item in items) {
        if (item is! Map) continue;
        final at = (item['title'] ?? '').toString().trim().toLowerCase();
        if (at.isEmpty) continue;
        final matched = pass ? at == t : (t.contains(at) || at.contains(t));
        if (matched) {
          final id = item['id']?.toString();
          if (id != null && id.isNotEmpty) return id;
        }
      }
    }
  } catch (_) {}
  return null;
}

bool _hasAny(String text, List<String> words) =>
    words.any((w) => text.contains(w));

/// Routes notifications whose payload is missing (or lacks target IDs)
/// to the relevant app section based on type + title/body keywords.
Future<bool> _openFallbackTarget(
  BuildContext context,
  String type,
  String text,
) async {
  void go(String route) {
    if (context.mounted) context.push(route);
  }

  // Ambassador/earnings keywords must be checked before booking/payment
  // because ambassador notifications mention bookings and payments.
  if (_hasAny(text, const [
    'ambassador',
    'commission',
    'payout',
    'referral',
    'ambassador balance',
  ])) {
    go('/ambassador');
    return true;
  }

  // Booking lifecycle notifications
  if (type == 'booking' ||
      _hasAny(text, const [
        'booking',
        'appointment',
        'reschedul',
        'deposit',
        'balance due',
        'remaining balance',
        'cash payment',
        'payment code',
        'service done',
        'has arrived',
        'check-in',
        'booking terms',
      ])) {
    go('/bookings');
    return true;
  }

  // Wallet / payment notifications not tied to a booking action
  if (type == 'payment' ||
      _hasAny(text, const [
        'wallet',
        'refund',
        'top up',
        'top-up',
        'topup',
        'payment successful',
        'payment confirmed',
        'payment received',
        'transfer',
      ])) {
    go('/wallet');
    return true;
  }

  // Chat notifications with no usable payload → chat list
  if (type.contains('chat') || type.contains('message')) {
    go('/chat/list');
    return true;
  }

  // Album/service-photo reminders for professionals
  if (type == 'reminder' ||
      _hasAny(text, const ['album', 'service photos', 'add photos'])) {
    go('/portfolio');
    return true;
  }

  // Moderation/account alerts → support
  if (type == 'alert' ||
      _hasAny(text, const ['suspended', 'moderation', 'content report'])) {
    go('/support/chat');
    return true;
  }

  // Reel/photo tags → open the reels feed
  if (_hasAny(text, const [
    'tagged you',
    'new reel',
    'new photo',
    'reel posted',
    'photo posted',
  ])) {
    await _openReelFeed(context);
    return true;
  }

  return false;
}

/// Opens the reels feed when the specific reel can't be identified.
Future<void> _openReelFeed(BuildContext context) async {
  try {
    final res = await ApiService.dio.get('/reels');
    final data = res.data;
    final raw = data is Map ? data['data'] : data;
    if (raw is List) {
      final reels = raw
          .whereType<Map>()
          .map((e) => Reel.fromJson(e.cast<String, dynamic>()))
          .toList();
      if (reels.isNotEmpty && context.mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ReelScreen(reels: reels, initialIndex: 0),
          ),
        );
        return;
      }
    }
  } catch (_) {}
  if (context.mounted) context.push('/all-galleries');
}

Future<void> _openReel(BuildContext context, String reelId) async {
  try {
    final res = await ApiService.dio.get('/reels/$reelId');
    final reel = Reel.fromJson(res.data['data'] as Map<String, dynamic>);
    if (!context.mounted) return;
    if (reel.isPhoto) {
      final url = ConfigService().replaceLocalhost(reel.videoUrl);
      showDialog(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: const Color(0xFF000000),
          insetPadding: EdgeInsets.zero,
          child: Stack(
            children: [
              InteractiveViewer(
                child: Center(
                  child: Image.network(
                    cacheWidth: 1000,
                    url,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.broken_image,
                      color: Colors.white54,
                      size: 64,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 24,
                right: 16,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(_),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReelScreen(reels: [reel], initialIndex: 0),
        ),
      );
    }
  } catch (_) {}
}
