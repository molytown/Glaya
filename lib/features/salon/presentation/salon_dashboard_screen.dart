import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/theme/colors.dart';
import '../data/salon_api.dart';
import '../data/salon_model.dart';

final mySalonProvider = FutureProvider<Salon?>((ref) => SalonApi.mySalon());

final salonMembershipProvider =
    FutureProvider<SalonMembership?>((ref) => SalonApi.membership());

/// Combined provider: owned salon + (when not owner) salon membership,
/// used to gate the dashboard to owners only.
final dashboardSalonProvider =
    FutureProvider<({Salon? salon, SalonMembership? membership})>((ref) async {
  final salon = await ref.watch(mySalonProvider.future);
  SalonMembership? membership;
  if (salon == null) {
    try {
      membership = await ref.watch(salonMembershipProvider.future);
    } catch (_) {}
  }
  return (salon: salon, membership: membership);
});

class SalonDashboardScreen extends ConsumerStatefulWidget {
  const SalonDashboardScreen({super.key});

  @override
  ConsumerState<SalonDashboardScreen> createState() =>
      _SalonDashboardScreenState();
}

class _SalonDashboardScreenState extends ConsumerState<SalonDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final salonAsync = ref.watch(dashboardSalonProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FA),
      appBar: AppBar(
        title: const Text('My Salon'),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1A1A1A),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_new, size: 20),
            tooltip: 'View public page',
            onPressed: () {
              final salon = salonAsync.valueOrNull?.salon;
              if (salon != null) {
                launchUrl(Uri.parse('https://glaya.space/salons/${salon.id}'),
                    mode: LaunchMode.externalApplication);
              }
            },
          ),
        ],
        bottom: salonAsync.valueOrNull?.salon != null
            ? TabBar(
                controller: _tabController,
                labelColor: GlayaColors.berry,
                unselectedLabelColor: Colors.grey,
                indicatorColor: GlayaColors.berry,
                tabs: const [
                  Tab(text: 'Overview'),
                  Tab(text: 'Profile'),
                  Tab(text: 'Staff'),
                  Tab(text: 'Bookings'),
                ],
              )
            : null,
      ),
      body: salonAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _message(
          icon: Icons.error_outline,
          title: 'Could not load your salon',
          subtitle: '$e',
        ),
        data: (data) {
          final salon = data.salon;
          final membership = data.membership;
          if (salon == null && membership?.membership != null) {
            final salonName = membership?.salon?.name;
            return _message(
              icon: Icons.lock_outline,
              title: 'Owners only',
              subtitle: 'The Salon Dashboard is for salon owners only.'
                  '${salonName != null ? ' You\'re a ${membership!.membership == 'invited' ? 'pending invite' : 'staff member'} of "$salonName".' : ''}',
            );
          }
          return salon == null
              ? const _CreateSalonView()
              : TabBarView(
                controller: _tabController,
                children: [
                  _OverviewTab(salon: salon),
                  _ProfileTab(salon: salon),
                  _StaffTab(salon: salon),
                  _BookingsTab(salon: salon),
                ],
              );
        },
      ),
    );
  }

  Widget _message(
      {required IconData icon, required String title, String? subtitle}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(title,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A1A1A))),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: Colors.grey)),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Shared bits ────────────────────────────────────────────────────────────────
Widget _card({required Widget child, EdgeInsets? padding}) {
  return Container(
    width: double.infinity,
    padding: padding ?? const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.04),
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: child,
  );
}

class _Field extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final int maxLines;
  final TextInputType? keyboardType;
  const _Field(this.label, this.controller,
      {this.maxLines = 1, this.keyboardType});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF6B7280))),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide:
                    BorderSide(color: GlayaColors.berry, width: 1.4)),
          ),
        ),
      ],
    );
  }
}

// ── Create salon ───────────────────────────────────────────────────────────────
class _CreateSalonView extends ConsumerStatefulWidget {
  const _CreateSalonView();

  @override
  ConsumerState<_CreateSalonView> createState() => _CreateSalonViewState();
}

class _CreateSalonViewState extends ConsumerState<_CreateSalonView> {
  final _name = TextEditingController();
  final _desc = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _country = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _website = TextEditingController();
  final _cover = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Salon name is required');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final payload = <String, dynamic>{
        'name': _name.text.trim(),
        if (_desc.text.trim().isNotEmpty) 'description': _desc.text.trim(),
        if (_address.text.trim().isNotEmpty) 'address': _address.text.trim(),
        if (_city.text.trim().isNotEmpty) 'city': _city.text.trim(),
        if (_state.text.trim().isNotEmpty) 'state': _state.text.trim(),
        if (_country.text.trim().isNotEmpty) 'country': _country.text.trim(),
        if (_phone.text.trim().isNotEmpty) 'phone': _phone.text.trim(),
        if (_email.text.trim().isNotEmpty) 'email': _email.text.trim(),
        if (_website.text.trim().isNotEmpty) 'website': _website.text.trim(),
        if (_cover.text.trim().isNotEmpty) 'coverImageUrl': _cover.text.trim(),
      };
      await SalonApi.create(payload);
      ref.invalidate(mySalonProvider);
    } catch (e) {
      setState(() => _error = 'Could not create salon: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.storefront_outlined,
                      size: 28, color: GlayaColors.berry),
                  SizedBox(width: 10),
                  Text('Create Your Salon',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1A1A1A))),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Set up your salon page, invite your team, and manage bookings in one place.',
                style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(_error!,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFFDC2626))),
                ),
              ],
              const SizedBox(height: 16),
              _Field('Salon Name *', _name),
              const SizedBox(height: 12),
              _Field('Description', _desc, maxLines: 3),
              const SizedBox(height: 12),
              _Field('Address', _address),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _Field('City', _city)),
                  const SizedBox(width: 10),
                  Expanded(child: _Field('State', _state)),
                ],
              ),
              const SizedBox(height: 12),
              _Field('Country', _country),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _Field('Phone', _phone, keyboardType: TextInputType.phone)),
                  const SizedBox(width: 10),
                  Expanded(child: _Field('Email', _email, keyboardType: TextInputType.emailAddress)),
                ],
              ),
              const SizedBox(height: 12),
              _Field('Website', _website),
              const SizedBox(height: 12),
              _Field('Cover Image URL', _cover),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _busy ? null : _submit,
                  icon: _busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.storefront_outlined, size: 18),
                  label: const Text('Create Salon'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: GlayaColors.berry,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Overview tab ───────────────────────────────────────────────────────────────
class _OverviewTab extends ConsumerStatefulWidget {
  final Salon salon;
  const _OverviewTab({required this.salon});

  @override
  ConsumerState<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends ConsumerState<_OverviewTab> {
  SalonStats? _stats;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await SalonApi.stats(widget.salon.id);
      if (mounted) setState(() => _stats = s);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    final items = [
      (Icons.calendar_month_outlined, 'Total Bookings', '${s?.totalBookings ?? '—'}'),
      (Icons.check_circle_outline, 'Completed', '${s?.completedBookings ?? '—'}'),
      (Icons.schedule, 'Upcoming', '${s?.upcomingBookings ?? '—'}'),
      (Icons.payments_outlined, 'Revenue', s != null ? '${s.revenue.toStringAsFixed(0)} FCFA' : '—'),
      (Icons.group_outlined, 'Active Staff', '${s?.staffCount ?? widget.salon.staffCount}'),
      (Icons.person_add_outlined, 'Pending Invites', '${s?.pendingInvites ?? '—'}'),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('Stats error: $_error',
                style: const TextStyle(fontSize: 12, color: Colors.red)),
          ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.5,
          children: items
              .map((it) => _card(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(it.$1, size: 22, color: GlayaColors.berry),
                        const SizedBox(height: 8),
                        Text(it.$3,
                            style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF1A1A1A))),
                        Text(it.$2,
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF6B7280))),
                      ],
                    ),
                  ))
              .toList(),
        ),
        const SizedBox(height: 16),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Salon Details',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: Color(0xFF1A1A1A))),
              const SizedBox(height: 12),
              _detailRow('Address',
                  [widget.salon.address, widget.salon.locationLabel]
                      .where((e) => e != null && e.isNotEmpty)
                      .join(', ')),
              _detailRow('Phone', widget.salon.phone ?? '—'),
              _detailRow('Email', widget.salon.email ?? '—'),
              _detailRow('Rating',
                  '${widget.salon.rating.toStringAsFixed(1)} (${widget.salon.reviewCount} reviews)'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(label,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF9CA3AF))),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontSize: 13, color: Color(0xFF1A1A1A))),
          ),
        ],
      ),
    );
  }
}

// ── Profile tab ────────────────────────────────────────────────────────────────
class _ProfileTab extends ConsumerStatefulWidget {
  final Salon salon;
  const _ProfileTab({required this.salon});

  @override
  ConsumerState<_ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends ConsumerState<_ProfileTab> {
  late final TextEditingController _name;
  late final TextEditingController _desc;
  late final TextEditingController _address;
  late final TextEditingController _city;
  late final TextEditingController _state;
  late final TextEditingController _country;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _website;
  late final TextEditingController _cover;
  late final TextEditingController _hours;
  bool _busy = false;
  String? _msg;
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = widget.salon;
    _name = TextEditingController(text: s.name);
    _desc = TextEditingController(text: s.description ?? '');
    _address = TextEditingController(text: s.address ?? '');
    _city = TextEditingController(text: s.city ?? '');
    _state = TextEditingController(text: s.state ?? '');
    _country = TextEditingController(text: s.country ?? '');
    _phone = TextEditingController(text: s.phone ?? '');
    _email = TextEditingController(text: s.email ?? '');
    _website = TextEditingController(text: s.website ?? '');
    _cover = TextEditingController(text: s.coverImageUrl ?? '');
    _hours = TextEditingController(
        text: s.openingHours != null ? jsonEncode(s.openingHours) : '');
  }

  @override
  void dispose() {
    for (final c in [
      _name, _desc, _address, _city, _state, _country,
      _phone, _email, _website, _cover, _hours,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _msg = null;
      _error = null;
    });
    try {
      Map<String, dynamic>? hours;
      if (_hours.text.trim().isNotEmpty) {
        // Accept "day: hours" lines or JSON — keep it simple: JSON only
        try {
          hours = _parseHours(_hours.text);
        } catch (_) {
          setState(() => _error =
              'Opening hours must be JSON like {"monday":"09:00-18:00"}');
          setState(() => _busy = false);
          return;
        }
      }
      final payload = <String, dynamic>{
        'name': _name.text.trim(),
        if (_desc.text.trim().isNotEmpty) 'description': _desc.text.trim(),
        if (_address.text.trim().isNotEmpty) 'address': _address.text.trim(),
        if (_city.text.trim().isNotEmpty) 'city': _city.text.trim(),
        if (_state.text.trim().isNotEmpty) 'state': _state.text.trim(),
        if (_country.text.trim().isNotEmpty) 'country': _country.text.trim(),
        if (_phone.text.trim().isNotEmpty) 'phone': _phone.text.trim(),
        if (_email.text.trim().isNotEmpty) 'email': _email.text.trim(),
        if (_website.text.trim().isNotEmpty) 'website': _website.text.trim(),
        if (_cover.text.trim().isNotEmpty) 'coverImageUrl': _cover.text.trim(),
        if (hours != null) 'openingHours': hours,
      };
      await SalonApi.update(widget.salon.id, payload);
      ref.invalidate(mySalonProvider);
      setState(() => _msg = 'Saved');
    } catch (e) {
      setState(() => _error = 'Save failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // Tolerant parser: full JSON object, or "monday: 09:00-18:00" per line.
  Map<String, dynamic> _parseHours(String text) {
    final t = text.trim();
    if (t.startsWith('{')) {
      final decoded = jsonDecode(t);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      throw const FormatException('not an object');
    }
    final map = <String, dynamic>{};
    for (final line in t.split('\n')) {
      final idx = line.indexOf(':');
      if (idx > 0) {
        map[line.substring(0, idx).trim().toLowerCase()] =
            line.substring(idx + 1).trim();
      }
    }
    if (map.isEmpty) throw const FormatException('empty');
    return map;
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_error != null) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(_error!,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFFDC2626))),
                ),
              ],
              if (_msg != null) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(_msg!,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF16A34A))),
                ),
              ],
              _Field('Name', _name),
              const SizedBox(height: 12),
              _Field('Description', _desc, maxLines: 3),
              const SizedBox(height: 12),
              _Field('Address', _address),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _Field('City', _city)),
                  const SizedBox(width: 10),
                  Expanded(child: _Field('State', _state)),
                ],
              ),
              const SizedBox(height: 12),
              _Field('Country', _country),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _Field('Phone', _phone)),
                  const SizedBox(width: 10),
                  Expanded(child: _Field('Email', _email)),
                ],
              ),
              const SizedBox(height: 12),
              _Field('Website', _website),
              const SizedBox(height: 12),
              _Field('Cover Image URL', _cover),
              const SizedBox(height: 12),
              _Field(
                'Opening Hours — JSON or "day: hours" per line\ne.g. {"monday":"09:00-18:00"}',
                _hours,
                maxLines: 4,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _busy ? null : _save,
                  icon: _busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.save_outlined, size: 18),
                  label: const Text('Save Changes'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: GlayaColors.berry,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Staff tab ──────────────────────────────────────────────────────────────────
class _StaffTab extends ConsumerStatefulWidget {
  final Salon salon;
  const _StaffTab({required this.salon});

  @override
  ConsumerState<_StaffTab> createState() => _StaffTabState();
}

class _StaffTabState extends ConsumerState<_StaffTab> {
  List<Map<String, dynamic>>? _staff;
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _msg;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await SalonApi.staff(widget.salon.id);
      if (mounted) setState(() => _staff = list);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _invite() async {
    if (_phoneCtrl.text.trim().isEmpty && _emailCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Enter a phone number or email to invite');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _msg = null;
    });
    try {
      final payload = <String, dynamic>{
        if (_phoneCtrl.text.trim().isNotEmpty) 'phone': _phoneCtrl.text.trim(),
        if (_emailCtrl.text.trim().isNotEmpty) 'email': _emailCtrl.text.trim(),
      };
      await SalonApi.inviteStaff(widget.salon.id, payload);
      _phoneCtrl.clear();
      _emailCtrl.clear();
      setState(() => _msg =
          'Invitation sent — the professional will see it in their profile.');
      _load();
      ref.invalidate(mySalonProvider);
    } catch (e) {
      setState(() => _error = 'Invite failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _approve(String id) async {
    try {
      await SalonApi.approveStaff(widget.salon.id, id);
      _load();
      ref.invalidate(mySalonProvider);
    } catch (e) {
      setState(() => _error = 'Approve failed: $e');
    }
  }

  Future<void> _remove(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove staff member?'),
        content: const Text(
            'They will no longer be listed as part of this salon.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove',
                  style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await SalonApi.removeStaff(widget.salon.id, id);
      _load();
      ref.invalidate(mySalonProvider);
    } catch (e) {
      setState(() => _error = 'Remove failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final staff = _staff;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.person_add_outlined,
                      size: 20, color: GlayaColors.berry),
                  SizedBox(width: 8),
                  Text('Invite a professional',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15)),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'They must already have a professional account on Glaya. Invites appear on their profile for approval.',
                style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Phone',
                  isDense: true,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: 'or Email',
                  isDense: true,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!,
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFFDC2626))),
              ],
              if (_msg != null) ...[
                const SizedBox(height: 10),
                Text(_msg!,
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF16A34A))),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _busy ? null : _invite,
                  icon: _busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_outlined, size: 17),
                  label: const Text('Send Invite'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: GlayaColors.berry,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Team (${staff?.length ?? '…'})',
            style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: Color(0xFF1A1A1A))),
        const SizedBox(height: 10),
        if (staff == null)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator()))
        else if (staff.isEmpty)
          const Text('No staff yet.',
              style: TextStyle(color: Colors.grey))
        else
          ...staff.map((m) {
            final membership = m['membership']?.toString() ?? '';
            final name = m['name']?.toString() ?? 'Professional';
            final id = m['id']?.toString() ?? '';
            final photo = m['photoUrl']?.toString();
            final category = m['category'] is Map
                ? m['category']['name']?.toString()
                : null;
            final rating = m['rating'];
            final isActive = membership == 'active';
            final isOwner = m['isOwner'] == true;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor:
                        GlayaColors.berry.withValues(alpha: 0.1),
                    backgroundImage:
                        photo != null ? NetworkImage(photo) : null,
                    child: photo == null
                        ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                            style: TextStyle(
                                color: GlayaColors.berry,
                                fontWeight: FontWeight.w700))
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: Color(0xFF1A1A1A))),
                        Text(
                          '${category ?? m['businessName'] ?? 'Professional'} · ★ ${rating != null ? double.tryParse('$rating')?.toStringAsFixed(1) ?? 'New' : 'New'} (${m['reviews'] ?? 0})',
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFF6B7280)),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isOwner
                          ? GlayaColors.berry.withValues(alpha: 0.12)
                          : isActive
                              ? const Color(0xFFDCFCE7)
                              : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      isOwner ? 'Owner' : (isActive ? 'Active' : 'Invited'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isOwner
                            ? GlayaColors.berry
                            : isActive
                                ? const Color(0xFF16A34A)
                                : const Color(0xFFD97706),
                      ),
                    ),
                  ),
                  if (!isOwner) ...[
                    const SizedBox(width: 8),
                    if (!isActive)
                      IconButton(
                        icon: const Icon(Icons.check_circle_outline,
                            color: Color(0xFF16A34A), size: 20),
                        tooltip: 'Approve',
                        onPressed: () => _approve(id),
                      ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: Color(0xFFDC2626), size: 20),
                      tooltip: 'Remove',
                      onPressed: () => _remove(id),
                    ),
                  ],
                ],
              ),
            );
          }),
      ],
    );
  }
}

// ── Bookings tab ───────────────────────────────────────────────────────────────
class _BookingsTab extends ConsumerStatefulWidget {
  final Salon salon;
  const _BookingsTab({required this.salon});

  @override
  ConsumerState<_BookingsTab> createState() => _BookingsTabState();
}

class _BookingsTabState extends ConsumerState<_BookingsTab> {
  List<Map<String, dynamic>>? _bookings;
  int _total = 0;
  int _page = 1;
  String _status = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load([int page = 1]) async {
    try {
      final res = await SalonApi.bookings(widget.salon.id,
          page: page, status: _status);
      if (mounted) {
        setState(() {
          _bookings = res['bookings'] as List<Map<String, dynamic>>;
          _total = res['total'] as int;
          _page = page;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'completed':
        return const Color(0xFF16A34A);
      case 'confirmed':
      case 'accepted':
        return const Color(0xFF2563EB);
      case 'cancelled':
      case 'rejected':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFFD97706);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookings = _bookings;
    final totalPages = (_total / 20).ceil().clamp(1, 9999);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _status.isEmpty ? null : _status,
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  hint: const Text('All statuses', style: TextStyle(fontSize: 13)),
                  items: const [
                    DropdownMenuItem(value: 'pending', child: Text('Pending')),
                    DropdownMenuItem(value: 'confirmed', child: Text('Confirmed')),
                    DropdownMenuItem(value: 'completed', child: Text('Completed')),
                    DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
                  ],
                  onChanged: (v) {
                    setState(() => _status = v ?? '');
                    _load(1);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Text('$_total booking${_total == 1 ? '' : 's'}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('Error: $_error',
                style: const TextStyle(fontSize: 12, color: Colors.red)),
          ),
        Expanded(
          child: bookings == null
              ? const Center(child: CircularProgressIndicator())
              : bookings.isEmpty
                  ? const Center(
                      child: Text('No bookings yet for this salon.',
                          style: TextStyle(color: Colors.grey)))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: bookings.length + (totalPages > 1 ? 1 : 0),
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        if (i >= bookings.length) {
                          return Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              TextButton(
                                onPressed: _page > 1 ? () => _load(_page - 1) : null,
                                child: const Text('Previous'),
                              ),
                              Text('Page $_page of $totalPages'),
                              TextButton(
                                onPressed: _page < totalPages ? () => _load(_page + 1) : null,
                                child: const Text('Next'),
                              ),
                            ],
                          );
                        }
                        final b = bookings[i];
                        final status = b['status']?.toString() ?? '';
                        final customer = b['customer'] is Map
                            ? b['customer']['name']?.toString()
                            : null;
                        final pro = b['professional'] is Map
                            ? b['professional']['name']?.toString()
                            : null;
                        final service = b['service'] is Map
                            ? b['service']['name']?.toString()
                            : null;
                        final scheduled = b['scheduledAt'];
                        final amount = b['agreedAmount'] ??
                            (b['service'] is Map
                                ? b['service']['price']
                                : null);
                        final currency = b['service'] is Map
                            ? b['service']['currency']?.toString()
                            : null;
                        return _card(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      service ?? 'Booking',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: Color(0xFF1A1A1A)),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: _statusColor(status)
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      status,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: _statusColor(status),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Customer: ${customer ?? '—'}  ·  Pro: ${pro ?? '—'}',
                                style: const TextStyle(
                                    fontSize: 12, color: Color(0xFF6B7280)),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    scheduled != null
                                        ? DateFormat('MMM d, yyyy · HH:mm')
                                            .format(DateTime.tryParse(
                                                    scheduled.toString()) ??
                                                DateTime.now())
                                        : '—',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF6B7280)),
                                  ),
                                  if (amount != null)
                                    Text(
                                      '${NumberFormat('#,##0').format(double.tryParse('$amount') ?? 0)} ${currency ?? ''}',
                                      style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF1A1A1A)),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
