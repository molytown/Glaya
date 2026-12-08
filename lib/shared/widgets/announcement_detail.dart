import 'dart:convert';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../services/api_service.dart';
import '../services/config_service.dart';
import '../theme/colors.dart';
import '../utils/responsive_helper.dart';
import 'page_slide_out.dart';

/// Opens an announcement detail view.
///
/// - Desktop (>=1024px): right-side slide-out panel.
/// - Mobile/tablet: centered dialog popup.
///
/// [notificationId] is optional — when provided the matching in-app
/// notification is marked as read.
Future<void> showAnnouncementDetail(
  BuildContext context,
  String announcementId, {
  String? notificationId,
}) async {
  Map<String, dynamic>? announcement;
  try {
    final res = await ApiService.dio.get('/notifications/announcements/$announcementId');
    if (res.data is Map && res.data['success'] == true) {
      announcement = (res.data['data'] as Map).cast<String, dynamic>();
    }
  } catch (_) {}

  if (!context.mounted) return;

  if (announcement == null) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load announcement')),
      );
    }
    return;
  }

  if (notificationId != null && notificationId.isNotEmpty) {
    ApiService.dio.put('/notifications/$notificationId/read').then((_) {}).catchError((_) {});
  }

  final body = _AnnouncementDetailBody(announcement: announcement);

  if (ResponsiveHelper.isDesktop(context)) {
    await showPageSlideOut(context, title: 'Announcement', child: body);
  } else {
    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 480,
            maxHeight: MediaQuery.of(context).size.height * 0.78,
          ),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.78,
            child: body,
          ),
        ),
      ),
    );
  }
}

class _AnnouncementDetailBody extends StatefulWidget {
  final Map<String, dynamic> announcement;

  const _AnnouncementDetailBody({required this.announcement});

  @override
  State<_AnnouncementDetailBody> createState() =>
      _AnnouncementDetailBodyState();
}

class _AnnouncementDetailBodyState extends State<_AnnouncementDetailBody> {
  static const Color _fallbackTitleColor = Color(0xFF1A1A1A);

  Color _titleColor = _fallbackTitleColor;

  List<Map<String, dynamic>> get _media {
    final raw = widget.announcement['media'];
    if (raw is List) {
      return raw.whereType<Map>().map((m) => m.cast<String, dynamic>()).toList();
    }
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded.whereType<Map>().map((m) => m.cast<String, dynamic>()).toList();
        }
      } catch (_) {}
    }
    return [];
  }

  String? get _firstImageUrl {
    for (final item in _media) {
      if (item['type'] == 'video') continue;
      final url = item['url'] as String? ?? '';
      if (url.isNotEmpty) {
        return ConfigService().replaceLocalhost(url);
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _loadTitleColor();
  }

  Future<void> _loadTitleColor() async {
    final url = _firstImageUrl;
    if (url == null) return;
    final dominant = await _extractDominantColor(url);
    if (dominant == null || !mounted) return;
    setState(() => _titleColor = _adjustForContrast(dominant));
  }

  /// Downloads the image at a tiny size and averages its pixels to find the
  /// dominant color.
  static Future<Color?> _extractDominantColor(String url) async {
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200) return null;
      final codec = await ui.instantiateImageCodec(
        response.bodyBytes,
        targetWidth: 32,
      );
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      codec.dispose();
      if (byteData == null) return null;
      final pixels = byteData.buffer.asUint8List();
      var r = 0, g = 0, b = 0, count = 0;
      for (var i = 0; i + 3 < pixels.length; i += 4) {
        if (pixels[i + 3] < 128) continue;
        r += pixels[i];
        g += pixels[i + 1];
        b += pixels[i + 2];
        count++;
      }
      if (count == 0) return null;
      return Color.fromARGB(255, r ~/ count, g ~/ count, b ~/ count);
    } catch (_) {
      return null;
    }
  }

  /// Keeps the photo's hue but darkens it enough to stay readable on white.
  static Color _adjustForContrast(Color base) {
    final luminance =
        0.299 * base.r + 0.587 * base.g + 0.114 * base.b;
    final amount = luminance > 0.55 ? 0.5 : luminance > 0.3 ? 0.3 : 0.15;
    return Color.lerp(base, Colors.black, amount) ?? base;
  }

  @override
  Widget build(BuildContext context) {
    final media = _media;
    final announcement = widget.announcement;
    final title = announcement['title'] as String? ?? 'Announcement';
    final body = announcement['body'] as String? ?? '';
    final category = announcement['category'] as String? ?? 'announcement';
    final createdAt = DateTime.tryParse(announcement['createdAt'] as String? ?? '');
    final expired = announcement['expired'] == true;
    final actionLabel = announcement['actionLabel'] as String?;
    final actionType = announcement['actionType'] as String?;
    final actionValue = announcement['actionValue'] as String?;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header inside dialog (slide-out has its own header)
        if (!ResponsiveHelper.isDesktop(context))
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: _titleColor,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _CategoryBadge(category: category),
                    if (expired) ...[
                      const SizedBox(width: 8),
                      const _CategoryBadge(category: 'expired', label: 'Expired'),
                    ],
                    const Spacer(),
                    if (createdAt != null)
                      Text(
                        _formatDate(createdAt),
                        style: const TextStyle(fontSize: 12, color: Colors.black45),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!ResponsiveHelper.isDesktop(context)) ...[
                  // Title already shown in dialog header
                ] else ...[
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: _titleColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (media.isNotEmpty) ...[
                  SizedBox(
                    height: 220,
                    child: PageView.builder(
                      itemCount: media.length,
                      itemBuilder: (context, index) {
                        final item = media[index];
                        final url = ConfigService().replaceLocalhost(
                          item['url'] as String? ?? '',
                        );
                        if (item['type'] == 'video') {
                          return _VideoTile(url: url);
                        }
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: CachedNetworkImage(
                              imageUrl: url,
                              memCacheWidth: 1200,
                              fit: BoxFit.cover,
                              placeholder: (_, __) => Container(
                                color: Colors.black12,
                                child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                              ),
                              errorWidget: (_, __, ___) => Container(
                                color: Colors.black12,
                                child: const Icon(Icons.broken_image, color: Colors.black38),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (media.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Center(
                        child: Text(
                          '${media.length} attachments',
                          style: const TextStyle(fontSize: 12, color: Colors.black45),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                ],
                Text(
                  body,
                  style: const TextStyle(fontSize: 15, height: 1.55, color: Color(0xFF1A1A1A)),
                ),
                if (actionLabel != null && actionLabel.isNotEmpty && actionValue != null && actionValue.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: GlayaColors.berry,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => _handleAction(context, actionType, actionValue),
                      child: Text(actionLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _handleAction(BuildContext context, String? type, String value) async {
    // Dismiss the detail view first
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    if (!context.mounted) return;

    if (type == 'route') {
      if (value.startsWith('/')) {
        try {
          context.push(value);
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('This link is not available')),
            );
          }
        }
      }
      return;
    }

    // Default: external URL
    final uri = Uri.tryParse(value);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
  }

  String _formatDate(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final ampm = dt.hour < 12 ? 'AM' : 'PM';
    return '${months[dt.month - 1]} ${dt.day}, $h:${dt.minute.toString().padLeft(2, '0')} $ampm';
  }
}

class _CategoryBadge extends StatelessWidget {
  final String category;
  final String? label;

  const _CategoryBadge({required this.category, this.label});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (category) {
      'promo' => (const Color(0xFFFEE2E2), const Color(0xFFDC2626)),
      'maintenance' => (const Color(0xFFFEF3C7), const Color(0xFFD97706)),
      'feature' => (const Color(0xFFDBEAFE), const Color(0xFF2563EB)),
      'expired' => (const Color(0xFFE5E7EB), const Color(0xFF6B7280)),
      _ => (const Color(0xFFF3E8FF), const Color(0xFF9333EA)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(
        label ?? category[0].toUpperCase() + category.substring(1),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

class _VideoTile extends StatefulWidget {
  final String url;

  const _VideoTile({required this.url});

  @override
  State<_VideoTile> createState() => _VideoTileState();
}

class _VideoTileState extends State<_VideoTile> {
  VideoPlayerController? _controller;
  bool _initialized = false;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    try {
      await c.initialize();
      if (!mounted) { c.dispose(); return; }
      setState(() { _controller = c; _initialized = true; });
    } catch (_) {
      c.dispose();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _toggle() {
    final c = _controller;
    if (c == null) return;
    setState(() => _playing = !_playing);
    _playing ? c.play() : c.pause();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return GestureDetector(
      onTap: _initialized ? _toggle : null,
      child: Container(
        width: double.infinity,
        color: Colors.black,
        child: !_initialized || c == null
            ? const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
            : Stack(
                alignment: Alignment.center,
                children: [
                  AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)),
                  if (!_playing)
                    Container(
                      decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
                      padding: const EdgeInsets.all(14),
                      child: const Icon(Icons.play_arrow, color: Colors.white, size: 36),
                    ),
                ],
              ),
      ),
    );
  }
}
