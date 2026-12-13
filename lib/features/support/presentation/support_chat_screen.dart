import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../shared/services/api_service.dart';
import '../../../../shared/services/notification_websocket_service.dart';
import '../../../../shared/services/storage_service.dart';
import '../../../../shared/theme/colors.dart';
import '../../auth/presentation/providers/auth_notifier.dart';
import 'widgets/support_review_form.dart';

class SupportChatScreen extends ConsumerStatefulWidget {
  final String? initialCategory;

  const SupportChatScreen({super.key, this.initialCategory});

  @override
  ConsumerState<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends ConsumerState<SupportChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _notificationService = NotificationWebSocketService.instance;
  List<Map<String, dynamic>> _messages = [];
  String? _userId;
  bool _isLoading = true;
  String? _category;
  String? _ticketId;
  String? _ticketStatus;
  bool _reviewed = false;
  bool _categoryPromptShown = false;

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
    _initialize();
  }

  Future<void> _initialize() async {
    final userId = await StorageService.getUserId();
    _userId = userId;
    // New-ticket flow: category was picked on the tickets page — show a fresh
    // thread with the automated greeting instead of the merged message history.
    final isNewTicket = widget.initialCategory != null &&
        _categories.containsKey(widget.initialCategory);
    if (isNewTicket) {
      setState(() {
        _category = widget.initialCategory;
        _categoryPromptShown = true;
        _isLoading = false;
        _messages.add({
          'content':
              'Hi! Please explain your issue and our team will get back to you as soon as possible.',
          'senderId': 'glaya-support',
          'sender': {'name': 'Glaya Support', 'isAdmin': true},
          'createdAt': DateTime.now().toIso8601String(),
        });
      });
    }
    if (userId != null) {
      _notificationService.connect(userId);
      _notificationService.notificationStream.listen(_onNewMessage);
      _notificationService.professionalMessageStream.listen(_onNewMessage);
      if (isNewTicket) {
        // Fresh thread — greeting already added above.
      } else {
        await _loadTicketContext();
      }
    } else {
      setState(() => _isLoading = false);
    }
  }

  /// Opens the user's most recent active ticket thread so each ticket stays a
  /// separate conversation. Falls back to the merged feed only when the user
  /// has no tickets at all (legacy messages).
  Future<void> _loadTicketContext() async {
    try {
      final res = await ApiService.dio.get('/support/tickets');
      final tickets =
          (res.data['data'] as List).cast<Map<String, dynamic>>();
      Map<String, dynamic>? ticket;
      for (final t in tickets) {
        final s = t['status'] as String?;
        if (s == 'open' || s == 'assigned') {
          ticket = t;
          break;
        }
      }
      ticket ??= tickets.isNotEmpty ? tickets.first : null;
      if (ticket != null) {
        _ticketId = ticket['id'] as String?;
        _category = ticket['category'] as String?;
        _ticketStatus = ticket['status'] as String?;
        _reviewed = ticket['hasReview'] == true;
        await _loadTicketMessages();
        setState(() => _isLoading = false);
        if (_messages.isEmpty) _promptCategory();
        return;
      }
    } catch (_) {}
    await _loadMessages();
    if (_messages.isEmpty) _promptCategory();
  }

  void _promptCategory() {
    if (_categoryPromptShown) return;
    _categoryPromptShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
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
                  'What can we help you with?',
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
                      trailing: _category == e.key
                          ? Icon(Icons.check_circle,
                              color: GlayaColors.berry, size: 20)
                          : null,
                      onTap: () {
                        setState(() => _category = e.key);
                        Navigator.pop(ctx);
                      },
                    )),
              ],
            ),
          ),
        ),
      );
    });
  }

  IconData _categoryIcon(String key) {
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

  Future<void> _loadMessages() async {
    try {
      final response = await ApiService.dio.get('/support/messages');
      setState(() {
        _messages =
            (response.data['data'] as List).cast<Map<String, dynamic>>();
        _isLoading = false;
      });
      _scrollToBottom();
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _onNewMessage(Map<String, dynamic> data) {
    // Ignore non-message payloads (e.g. notification:new) — they have no content.
    if (data['content'] == null) return;
    // In new-ticket mode, ignore socket messages until the ticket exists —
    // they may belong to older conversations.
    if (widget.initialCategory != null && _ticketId == null) return;
    // When viewing a specific ticket, ignore messages from other tickets.
    if (_ticketId != null &&
        data['ticketId'] != null &&
        data['ticketId'] != _ticketId) {
      return;
    }
    setState(() {
      _messages.add(data);
    });
    _scrollToBottom();
  }

  Future<void> _loadTicketMessages() async {
    if (_ticketId == null) return;
    try {
      final response =
          await ApiService.dio.get('/support/tickets/$_ticketId/messages');
      final data = response.data['data'] as Map<String, dynamic>;
      setState(() {
        _messages = (data['messages'] as List).cast<Map<String, dynamic>>();
        _ticketStatus = data['ticket']?['status'] as String? ?? _ticketStatus;
        _reviewed = data['ticket']?['reviewed'] == true;
      });
      _scrollToBottom();
    } catch (_) {}
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();
    if (content.isEmpty ||
        _userId == null ||
        _ticketStatus == 'closed') {
      return;
    }

    setState(() {
      _messageController.clear();
      _messages.add({
        'content': content,
        'senderId': _userId,
        'createdAt': DateTime.now().toIso8601String(),
        'isOwn': true,
      });
    });

    try {
      final response = await ApiService.dio.post(
        '/support/message',
        data: {
          'content': content,
          if (_category != null) 'category': _category,
          if (_ticketId != null) 'ticketId': _ticketId,
        },
      );
      // First send creates the ticket — capture its id and load the real thread
      final newTicketId = response.data?['data']?['ticketId'] as String?;
      if (newTicketId != null && _ticketId == null) {
        _ticketId = newTicketId;
        await _loadTicketMessages();
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Failed to send message')));
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    final user = authState.valueOrNull;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Support Chat'),
        backgroundColor: GlayaColors.berry,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.support_agent,
                              size: 64,
                              color: GlayaColors.berry,
                            ),
                            SizedBox(height: 16),
                            Text(
                              'No messages yet',
                              style: TextStyle(
                                fontSize: 16,
                                color: Color(0xFF000000),
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Start a conversation with our support team',
                              style: TextStyle(
                                fontSize: 14,
                                color: Color(0xFFAAAAAA),
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final message = _messages[index];
                          final isOwn = message['senderId'] == _userId;
                          return _MessageBubble(
                            message: message,
                            isOwn: isOwn,
                            userName: isOwn ? user?.name : 'Support Team',
                          );
                        },
                      ),
          ),
          if (_ticketStatus == 'closed' && _ticketId != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF000000).withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: _reviewed
                  ? const Row(
                      children: [
                        Icon(Icons.check_circle,
                            color: Color(0xFF2E7D32), size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Thanks for your feedback!',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ],
                    )
                  : SupportReviewForm(
                      ticketId: _ticketId!,
                      onSubmitted: () => setState(() => _reviewed = true),
                    ),
            )
          else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Color(0xFF000000).withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: const BorderSide(color: Color(0xFFEEEEEE)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: const BorderSide(color: Color(0xFFEEEEEE)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(color: GlayaColors.berry),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  decoration: BoxDecoration(
                    color: GlayaColors.berry,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.send, color: Colors.white),
                    onPressed: _sendMessage,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final Map<String, dynamic> message;
  final bool isOwn;
  final String? userName;

  const _MessageBubble({
    required this.message,
    required this.isOwn,
    this.userName,
  });

  @override
  Widget build(BuildContext context) {
    final content = message['content'] as String? ?? '';
    final createdAt = message['createdAt'] as String?;

    String timeStr = '';
    if (createdAt != null) {
      try {
        final dt = DateTime.parse(createdAt);
        timeStr = DateFormat('h:mm a').format(dt);
      } catch (_) {}
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment:
            isOwn ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (!isOwn && userName != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                userName!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF000000),
                ),
              ),
            ),
          Row(
            mainAxisAlignment:
                isOwn ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              Container(
                constraints: const BoxConstraints(maxWidth: 280),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: isOwn ? GlayaColors.berry : const Color(0xFFF5F5F5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      content,
                      style: TextStyle(
                        fontSize: 14,
                        color: isOwn ? Colors.white : const Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      timeStr,
                      style: TextStyle(
                        fontSize: 10,
                        color: isOwn ? Colors.white70 : const Color(0xFF000000),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
