import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/services/config_service.dart';
import '../../../shared/theme/colors.dart';
import '../../reels/data/models/reel_model.dart';
import '../../reels/presentation/widgets/reels_widget.dart';
import '../data/salon_api.dart';
import '../data/salon_model.dart';

final salonDetailProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, id) async {
  final salon = await SalonApi.getById(id);
  List<SalonService> services = const [];
  List<Reel> reels = const [];
  List<Map<String, dynamic>> gallery = const [];
  try {
    services = await SalonApi.services(id);
  } catch (_) {}
  try {
    final media = await SalonApi.media(id);
    reels = media.reels;
    gallery = media.gallery;
  } catch (_) {}
  return {
    'salon': salon,
    'services': services,
    'reels': reels,
    'gallery': gallery,
  };
});

class SalonDetailScreen extends ConsumerWidget {
  final String salonId;
  const SalonDetailScreen({super.key, required this.salonId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(salonDetailProvider(salonId));

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FA),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text('Could not load salon\n$e',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey)),
          ),
        ),
        data: (data) {
          final salon = data['salon'] as Salon;
          final services = data['services'] as List<SalonService>;
          final reels = data['reels'] as List<Reel>;
          final gallery = data['gallery'] as List<Map<String, dynamic>>;
          return CustomScrollView(
            slivers: [
              // Cover hero
              SliverAppBar(
                expandedHeight: 220,
                pinned: true,
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF1A1A1A),
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (salon.coverImageUrl != null)
                        Image.network(salon.coverImageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _heroPlaceholder())
                      else
                        _heroPlaceholder(),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header card
                      _headerCard(context, salon),
                      const SizedBox(height: 16),
                      // Opening hours
                      if (salon.openingHours != null &&
                          salon.openingHours!.isNotEmpty)
                        _hoursCard(salon.openingHours!),
                      if (salon.openingHours != null &&
                          salon.openingHours!.isNotEmpty)
                        const SizedBox(height: 16),
                      // Team
                      if (salon.activeStaff.isNotEmpty) ...[
                        _sectionTitle(Icons.group_outlined, 'Our Team'),
                        const SizedBox(height: 10),
                        _staffGrid(context, salon),
                        const SizedBox(height: 16),
                      ],
                      // Glam Reels — aggregated from staff (widget has own header)
                      if (reels.isNotEmpty) ...[
                        ReelsWidget(reels: reels, contentPadding: EdgeInsets.zero),
                        const SizedBox(height: 16),
                      ],
                      // Gallery — portfolio media aggregated from staff
                      if (gallery.isNotEmpty) ...[
                        _sectionTitle(Icons.photo_library_outlined, 'Gallery'),
                        const SizedBox(height: 10),
                        _galleryGrid(context, gallery),
                        const SizedBox(height: 16),
                      ],
                      // Services
                      _sectionTitle(Icons.design_services_outlined,
                          'Services & Pricing'),
                      const SizedBox(height: 10),
                      if (services.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'No services listed yet — browse our team and book directly.',
                            style: TextStyle(color: Colors.grey, fontSize: 13),
                          ),
                        )
                      else
                        ..._serviceGroups(context, services),
                      if (salon.owner != null) ...[
                        const SizedBox(height: 20),
                        Center(
                          child: Text(
                            'Owned by ${salon.owner!.businessName ?? salon.owner!.name ?? 'a professional'}',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey),
                          ),
                        ),
                      ],
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _heroPlaceholder() {
    return Container(
      color: GlayaColors.berry.withValues(alpha: 0.08),
      child: Center(
        child: Icon(Icons.content_cut, size: 64, color: GlayaColors.berry),
      ),
    );
  }

  Widget _headerCard(BuildContext context, Salon salon) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      salon.name,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.star,
                            size: 16, color: Color(0xFFF59E0B)),
                        const SizedBox(width: 4),
                        Text(
                          '${salon.rating.toStringAsFixed(1)} (${salon.reviewCount} reviews)',
                          style: const TextStyle(
                              fontSize: 13, color: Color(0xFF6B7280)),
                        ),
                        const SizedBox(width: 12),
                        const Icon(Icons.group_outlined,
                            size: 15, color: Color(0xFF6B7280)),
                        const SizedBox(width: 4),
                        Text(
                          '${salon.staffCount} pro${salon.staffCount == 1 ? '' : 's'}',
                          style: const TextStyle(
                              fontSize: 13, color: Color(0xFF6B7280)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (salon.locationLabel.isNotEmpty || salon.address != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.place_outlined,
                    size: 15, color: Color(0xFF6B7280)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    [salon.address, salon.locationLabel]
                        .where((e) => e != null && e.isNotEmpty)
                        .join(', '),
                    style: const TextStyle(
                        fontSize: 13, color: Color(0xFF6B7280)),
                  ),
                ),
                if (salon.lat != null && salon.lng != null)
                  TextButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse(
                          'https://www.google.com/maps/dir/?api=1&destination=${salon.lat},${salon.lng}'),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.navigation_outlined, size: 14),
                    label: const Text('Directions',
                        style: TextStyle(fontSize: 12)),
                    style: TextButton.styleFrom(
                      foregroundColor: GlayaColors.berry,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
              ],
            ),
          ],
          if (salon.description != null && salon.description!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              salon.description!,
              style: const TextStyle(
                  fontSize: 13, color: Color(0xFF4B5563), height: 1.5),
            ),
          ],
          if ([salon.phone, salon.email, salon.website]
              .any((e) => e != null && e.isNotEmpty)) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                if (salon.phone != null)
                  _contactItem(Icons.phone_outlined, salon.phone!,
                      'tel:${salon.phone}'),
                if (salon.email != null)
                  _contactItem(Icons.mail_outline, salon.email!,
                      'mailto:${salon.email}'),
                if (salon.website != null)
                  _contactItem(Icons.language, 'Website', salon.website!),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _contactItem(IconData icon, String label, String url) {
    return GestureDetector(
      onTap: () => launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: GlayaColors.berry),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  fontSize: 12,
                  color: GlayaColors.berry,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _hoursCard(Map<String, dynamic> hours) {
    const dayLabels = {
      'monday': 'Monday',
      'tuesday': 'Tuesday',
      'wednesday': 'Wednesday',
      'thursday': 'Thursday',
      'friday': 'Friday',
      'saturday': 'Saturday',
      'sunday': 'Sunday',
    };
    final rows = hours.entries
        .where((e) => e.value != null && '${e.value}'.trim().isNotEmpty)
        .map((e) => (
              dayLabels[e.key.toLowerCase()] ?? e.key,
              '${e.value}',
            ))
        .toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.schedule, size: 17, color: GlayaColors.berry),
              SizedBox(width: 8),
              Text('Opening Hours',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ],
          ),
          const SizedBox(height: 10),
          ...rows.map((r) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(r.$1,
                        style: const TextStyle(
                            fontSize: 13, color: Color(0xFF6B7280))),
                    Text(r.$2,
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1A1A1A))),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _sectionTitle(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 18, color: GlayaColors.berry),
        const SizedBox(width: 8),
        Text(title,
            style: const TextStyle(
                fontWeight: FontWeight.w700, fontSize: 16, color: Color(0xFF1A1A1A))),
      ],
    );
  }

  String _resolveMediaUrl(dynamic url) {
    if (url == null) return '';
    final str = url.toString();
    if (str.isEmpty) return '';
    if (str.startsWith('http')) {
      return ConfigService().replaceLocalhost(str);
    }
    return '${ConfigService().socketUrl}$str';
  }

  Widget _galleryGrid(
      BuildContext context, List<Map<String, dynamic>> gallery) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: gallery.length,
      itemBuilder: (context, i) {
        final item = gallery[i];
        final thumb = _resolveMediaUrl(
            item['thumbnailUrl'] ?? item['mediaUrl']);
        final full = _resolveMediaUrl(item['mediaUrl']);
        final isVideo = item['mediaType']?.toString() == 'video';
        final credit = item['professionalName']?.toString();
        return GestureDetector(
          onTap: full.isEmpty
              ? null
              : () => launchUrl(Uri.parse(full),
                  mode: LaunchMode.externalApplication),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (thumb.isNotEmpty)
                  Image.network(thumb,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                          color: Colors.grey.shade200,
                          child: const Icon(Icons.broken_image_outlined,
                              color: Colors.grey)))
                else
                  Container(color: Colors.grey.shade200),
                if (isVideo)
                  const Center(
                    child: Icon(Icons.play_circle_fill,
                        color: Colors.white70, size: 28),
                  ),
                if (credit != null && credit.isNotEmpty)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 3),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black54],
                        ),
                      ),
                      child: Text(credit,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w600)),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _staffGrid(BuildContext context, Salon salon) {
    final staff = salon.activeStaff;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.4,
      ),
      itemCount: staff.length,
      itemBuilder: (context, i) {
        final m = staff[i];
        return GestureDetector(
          onTap: () => context.push('/professional/${m.id}'),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: GlayaColors.berry.withValues(alpha: 0.1),
                  backgroundImage:
                      m.photoUrl != null ? NetworkImage(m.photoUrl!) : null,
                  child: m.photoUrl == null
                      ? Text(
                          (m.name ?? '?')[0].toUpperCase(),
                          style: TextStyle(
                              color: GlayaColors.berry,
                              fontWeight: FontWeight.w700),
                        )
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              m.name ?? 'Professional',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: Color(0xFF1A1A1A)),
                            ),
                          ),
                          if (m.isOwner) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: GlayaColors.berry
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text('Owner',
                                  style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: GlayaColors.berry)),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        m.categoryName ?? m.businessName ?? 'Professional',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFF6B7280)),
                      ),
                      Row(
                        children: [
                          const Icon(Icons.star,
                              size: 11, color: Color(0xFFF59E0B)),
                          const SizedBox(width: 2),
                          Text(
                            m.rating != null
                                ? m.rating!.toStringAsFixed(1)
                                : 'New',
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF6B7280)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _serviceGroups(BuildContext context, List<SalonService> services) {
    final groups = <String, List<SalonService>>{};
    final proNames = <String, SalonStaff?>{};
    for (final s in services) {
      groups.putIfAbsent(s.professionalId, () => []).add(s);
      proNames[s.professionalId] = s.professional;
    }
    return groups.entries.map((entry) {
      final pro = proNames[entry.key];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (pro != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () => context.push('/professional/${pro.id}'),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      pro.name ?? 'Professional',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: GlayaColors.berry),
                    ),
                    const Icon(Icons.chevron_right,
                        size: 16, color: Colors.grey),
                  ],
                ),
              ),
            ),
          ...entry.value.map((svc) => _serviceRow(context, svc)),
          const SizedBox(height: 14),
        ],
      );
    }).toList();
  }

  Widget _serviceRow(BuildContext context, SalonService svc) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(svc.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: Color(0xFF1A1A1A))),
                const SizedBox(height: 3),
                Text(
                  '${svc.durationMins} min${svc.categoryName != null ? ' · ${svc.categoryName}' : ''}',
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFF9CA3AF)),
                ),
              ],
            ),
          ),
          Text(
            '${svc.price.toStringAsFixed(0)} ${svc.currency ?? ''}',
            style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: Color(0xFF1A1A1A)),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            onPressed: () {
              final proId = svc.professionalId.isNotEmpty
                  ? svc.professionalId
                  : svc.professional?.id;
              if (proId == null || proId.isEmpty) return;
              context.push(
                '/book/$proId?service=${svc.id}&salon=${salonId}',
                extra: svc.id,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: GlayaColors.berry,
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              elevation: 0,
            ),
            child: const Text('Book',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
