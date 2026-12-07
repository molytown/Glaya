import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/colors.dart';

class OpeningHoursDisplay extends ConsumerWidget {
  final String professionalId;
  final bool isOwnProfile;
  final VoidCallback? onEditClick;

  /// Availability rules from the professional profile payload
  /// (`data.availability`: dayOfWeek, startTime, endTime, isBlocked).
  final List<dynamic>? availability;

  const OpeningHoursDisplay({
    super.key,
    required this.professionalId,
    this.isOwnProfile = false,
    this.onEditClick,
    this.availability,
  });

  static const _days = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = availability ?? const [];
    final today = DateTime.now().weekday % 7; // 0=Sunday

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Opening Hours',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF1A1A1A)),
                ),
              ),
              if (isOwnProfile && onEditClick != null)
                TextButton(
                  onPressed: onEditClick,
                  child: Text('Edit', style: TextStyle(color: GlayaColors.berry, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (rules.isEmpty)
            const Text('No schedule available', style: TextStyle(fontSize: 13, color: Color(0xFF000000)))
          else
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.5,
              children: List.generate(7, (dayIndex) {
                final slots = _getSlotsForDay(rules, dayIndex);
                return _buildDayCell(
                  _days[dayIndex],
                  slots,
                  dayIndex == today,
                );
              }),
            ),
        ],
      ),
    );
  }

  List<dynamic> _getSlotsForDay(List<dynamic> rules, int dayOfWeek) {
    return rules.where((a) {
      final day = a['dayOfWeek'] as int? ?? a['day_of_week'] as int? ?? 0;
      return day == dayOfWeek;
    }).toList();
  }

  Widget _buildDayCell(String shortDay, List<dynamic> slots, bool isToday) {
    final isBlocked = (s) => s['isBlocked'] as bool? ?? s['is_blocked'] as bool? ?? false;
    final openSlots = slots.where((s) => !isBlocked(s)).toList();
    final isClosed = slots.isEmpty || openSlots.isEmpty;

    String range = '';
    if (!isClosed) {
      final first = openSlots.first;
      final openTime = first['startTime'] ?? first['start_time'] ?? first['openTime'] ?? first['open_time'];
      final closeTime = first['endTime'] ?? first['end_time'] ?? first['closeTime'] ?? first['close_time'];
      if (openTime != null && closeTime != null) {
        range = '${_formatTimeCompact(openTime)}–${_formatTimeCompact(closeTime)}';
      } else {
        range = 'Open';
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        color: isToday ? GlayaColors.berry.withValues(alpha: 0.08) : const Color(0xFFF8F8F8),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isToday ? GlayaColors.berry.withValues(alpha: 0.4) : const Color(0xFFEEEEEE),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            shortDay,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isToday ? GlayaColors.berry : const Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            isClosed ? 'Closed' : range,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
              color: isClosed ? const Color(0xFF999999) : const Color(0xFF000000),
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  /// "HH:MM:SS" -> compact "6AM" / "6:30PM" for grid cells.
  String _formatTimeCompact(dynamic time) {
    if (time == null) return '';
    final parts = time.toString().split(':');
    if (parts.length < 2) return time.toString();
    final hour = int.tryParse(parts[0]) ?? 0;
    final minute = int.tryParse(parts[1]) ?? 0;
    final period = hour >= 12 ? 'PM' : 'AM';
    final hour12 = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
    final h = hour == 24 ? 12 : hour12;
    final suffix = hour >= 24 ? 'AM' : period;
    return minute == 0
        ? '$h$suffix'
        : '$h:${minute.toString().padLeft(2, '0')}$suffix';
  }
}
