import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../shared/services/api_service.dart';
import '../../../../shared/theme/colors.dart';
import 'support_ticket_detail_screen.dart';

class SupportTicketsScreen extends ConsumerStatefulWidget {
  const SupportTicketsScreen({super.key});

  @override
  ConsumerState<SupportTicketsScreen> createState() =>
      _SupportTicketsScreenState();
}

class _SupportTicketsScreenState extends ConsumerState<SupportTicketsScreen> {
  List<Map<String, dynamic>> _tickets = [];
  bool _isLoading = true;

  static const _categories = <String, String>{
    'account': 'Account',
    'payment': 'Payment',
    'booking': 'Booking',
    'service': 'Service',
    'advert': 'Advert',
    'content': 'Content (Reels & Photos)',
    'something_else': 'Something else',
  };

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  Future<void> _loadTickets() async {
    try {
      final response = await ApiService.dio.get('/support/tickets');
      setState(() {
        _tickets =
            (response.data['data'] as List).cast<Map<String, dynamic>>();
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  IconData _categoryIcon(String? key) {
    switch (key) {
      case 'account':
        return Icons.person_outline;
      case 'payment':
        return Icons.payments_outlined;
      case 'booking':
        return Icons.calendar_today_outlined;
      case 'service':
        return Icons.design_services_outlined;
      case 'advert':
        return Icons.campaign_outlined;
      case 'content':
        return Icons.perm_media_outlined;
      default:
        return Icons.help_outline;
    }
  }

  Color _statusColor(String? status) {
    switch (status) {
      case 'open':
        return Colors.orange;
      case 'assigned':
        return Colors.blue;
      case 'resolved':
        return Colors.green;
      case 'closed':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  String _statusLabel(String? status) {
    switch (status) {
      case 'open':
        return 'Open';
      case 'assigned':
        return 'In progress';
      case 'resolved':
        return 'Resolved';
      case 'closed':
        return 'Closed';
      default:
        return status ?? '';
    }
  }

  void _showCreateTicketSheet() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Create a new ticket',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Choose a topic so the right team can help you.',
                style: TextStyle(fontSize: 13, color: Color(0xFF000000)),
              ),
              const SizedBox(height: 16),
              ..._categories.entries.map((e) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      _categoryIcon(e.key),
                      color: GlayaColors.berry,
                      size: 22,
                    ),
                    title: Text(e.value,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                    onTap: () {
                      Navigator.pop(ctx);
                      context.push('/support/chat', extra: e.key);
                    },
                  )),
            ],
          ),
        ),
      ),
    );
  }

  String _timeAgo(String? iso) {
    if (iso == null) return '';
    try {
      final dt = DateTime.parse(iso);
      final diff = DateTime.now().difference(dt);
      if (diff.inMinutes < 1) return 'just now';
      if (diff.inHours < 1) return '${diff.inMinutes}m ago';
      if (diff.inDays < 1) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return DateFormat('d MMM y').format(dt);
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Support'),
        backgroundColor: GlayaColors.berry,
        foregroundColor: Colors.white,
        actions: [
          TextButton.icon(
            onPressed: _showCreateTicketSheet,
            icon: const Icon(Icons.add, color: Colors.white, size: 18),
            label: const Text(
              'New ticket',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _tickets.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.support_agent,
                            size: 64, color: GlayaColors.berry),
                        const SizedBox(height: 16),
                        const Text(
                          'No support tickets yet',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Start a conversation and it will show up here.',
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(fontSize: 14, color: Color(0xFF000000)),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: _showCreateTicketSheet,
                          icon: const Icon(Icons.add_comment_outlined),
                          label: const Text('Create new ticket'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: GlayaColors.berry,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadTickets,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _tickets.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final t = _tickets[index];
                      final category = t['category'] as String?;
                      final status = t['status'] as String?;
                      final preview = t['lastMessage'] as String?;
                      final count = t['messageCount'] as int? ?? 0;
                      return Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: Color(0xFFEEEEEE)),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          leading: CircleAvatar(
                            backgroundColor:
                                GlayaColors.berry.withValues(alpha: 0.12),
                            child: Icon(_categoryIcon(category),
                                color: GlayaColors.berry, size: 20),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _categories[category] ?? 'Support',
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _statusColor(status)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  _statusLabel(status),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: _statusColor(status),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (preview != null && preview.isNotEmpty)
                                Text(
                                  preview,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF000000)),
                                ),
                              const SizedBox(height: 2),
                              Text(
                                '${_timeAgo(t['lastMessageAt'] as String?)}'
                                '${count > 0 ? ' · $count messages' : ''}',
                                style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF000000)),
                              ),
                            ],
                          ),
                          trailing: const Icon(Icons.chevron_right,
                              color: Color(0xFF000000)),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  SupportTicketDetailScreen(ticket: t),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
