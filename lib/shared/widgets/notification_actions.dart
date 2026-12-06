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
  final payload = notificationPayload(notification);
  final type = notification['type'] as String?;
  final isChat = type?.contains('chat') == true ||
      type?.contains('message') == true;

  final reelId = payload?['reelId'] as String?;
  final albumId = payload?['albumId']?.toString();
  final bookingId = payload?['bookingId'] as String?;
  final announcementId = payload?['announcementId']?.toString();
  final isAnnouncement = type == 'announcement' ||
      (announcementId != null && announcementId.isNotEmpty);

  if (isAnnouncement && announcementId != null && announcementId.isNotEmpty) {
    await showAnnouncementDetail(
      context,
      announcementId,
      notificationId: notification['id']?.toString(),
    );
    return true;
  }
  if (isAnnouncement) {
    if (context.mounted) context.push('/notifications');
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
      await showBookingDetailSlideOut(context, bookingId);
    }
    return true;
  }
  if (isChat) {
    if (context.mounted) context.push('/support/chat');
    return true;
  }
  // Ambassador-related notifications (commission, payout, referral, wallet)
  if (payload != null &&
      (payload['payoutId'] != null ||
          payload['commissionId'] != null ||
          payload['ambassadorId'] != null)) {
    if (context.mounted) context.push('/ambassador');
    return true;
  }
  return false;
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
