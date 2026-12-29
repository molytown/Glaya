import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/theme/colors.dart';
import '../../data/salon_api.dart';
import '../../data/salon_model.dart';

final _salonCardProvider =
    FutureProvider<({Salon? owned, SalonMembership? membership})>((ref) async {
  Salon? owned;
  SalonMembership? membership;
  try {
    owned = await SalonApi.mySalon();
  } catch (_) {}
  try {
    membership = await SalonApi.membership();
  } catch (_) {}
  return (owned: owned, membership: membership);
});

/// Professional "My Salon" card — invite accept/decline, active membership,
/// owner dashboard link, or create-salon CTA.
class SalonCard extends ConsumerWidget {
  const SalonCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_salonCardProvider);

    return async.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (data) {
        final owned = data.owned;
        final membership = data.membership;

        // Owner → dashboard
        if (owned != null) {
          return _shell(
            context,
            icon: Icons.storefront_outlined,
            title: 'My Salon',
            subtitle:
                '${owned.name} · ${owned.staffCount} staff · Dashboard',
            onTap: () => context.push('/salon/dashboard'),
          );
        }

        // Pending invite
        if (membership?.membership == 'invited' && membership?.salon != null) {
          final salon = membership!.salon!;
          return _shell(
            context,
            icon: Icons.mail_outline,
            title: 'Salon Invitation',
            subtitle:
                '${salon.name}${salon.ownerName != null ? ' · Invited by ${salon.ownerName}' : ''}',
            onTap: () => context.push('/salons/${salon.id}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _actionBtn(
                  context,
                  ref,
                  label: 'Accept',
                  filled: true,
                  onTap: () => _respond(context, ref, true),
                ),
                const SizedBox(width: 8),
                _actionBtn(
                  context,
                  ref,
                  label: 'Decline',
                  filled: false,
                  onTap: () => _respond(context, ref, false),
                ),
              ],
            ),
          );
        }

        // Active staff membership
        if (membership?.membership == 'active' && membership?.salon != null) {
          final salon = membership!.salon!;
          return _shell(
            context,
            icon: Icons.groups_outlined,
            title: 'My Salon',
            subtitle: '${salon.name} · Staff member',
            onTap: () => context.push('/salons/${salon.id}'),
            trailing: TextButton(
              onPressed: () => _leave(context, ref),
              child: const Text('Leave',
                  style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFFDC2626),
                      fontWeight: FontWeight.w600)),
            ),
          );
        }

        // No salon → create CTA
        if (membership != null) {
          return _shell(
            context,
            icon: Icons.add_business_outlined,
            title: 'Own a salon?',
            subtitle: 'Create your salon page and manage your team',
            onTap: () => context.push('/salon/dashboard'),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }

  Future<void> _respond(
      BuildContext context, WidgetRef ref, bool accept) async {
    try {
      await SalonApi.respondToInvite(accept);
      ref.invalidate(_salonCardProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e')));
      }
    }
  }

  Future<void> _leave(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave salon?'),
        content: const Text(
            'You will no longer be listed as staff of this salon.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Leave',
                  style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await SalonApi.leave();
      ref.invalidate(_salonCardProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e')));
      }
    }
  }

  Widget _actionBtn(BuildContext context, WidgetRef ref,
      {required String label,
      required bool filled,
      required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: filled ? GlayaColors.berry : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(16),
          border: filled ? null : Border.all(color: Colors.grey.shade300),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: filled ? Colors.white : const Color(0xFF4B5563),
          ),
        ),
      ),
    );
  }

  Widget _shell(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: GlayaColors.berry.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: GlayaColors.berry, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: Color(0xFF1A1A1A))),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF6B7280))),
                ],
              ),
            ),
            if (trailing != null)
              trailing
            else
              const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}
