import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../shared/services/api_service.dart';
import '../../../../shared/services/notification_websocket_service.dart';
import '../../../../shared/services/storage_service.dart';
import '../../../../shared/theme/colors.dart';
import '../../auth/presentation/providers/auth_notifier.dart';
import 'widgets/support_review_form.dart';

class SupportTicketDetailScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> ticket;

  const SupportTicketDetailScreen({super.key, required this.ticket});

  @override
  ConsumerState<SupportTicketDetailScreen> createState() =>
      _SupportTicketDetailScreenState();
}

class _SupportTicketDetailScreenState
    extends ConsumerState<SupportTicketDetailScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _notificationService = NotificationWebSocketService.instance;
  List<Map<String, dynamic>> _messages = [];
  String? _userId;
  bool _isLoading = true;
  String? _status;
  String? _category;
  bool _reviewed = false;

  String get _ticketId => widget.ticket['id'] as String;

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
    _status = widget.ticket['status'] as String?;
    _category = widget.ticket['category'] as String?;
    _initialize();
  }

  Future<void> _initialize() async {
    final userId = await StorageService.getUserId();
    _userId = userId;
    if (userId != null) {
      _notificationService.connect(userId);
      _notificationService.notificationStream.listen(_onNewMessage);
      _notificationService.professionalMessageStream.listen(_onNewMessage);
      await _loadMessages();
    }
  }

  Future<void> _loadMessages() async {
    try {
      final response =
          await ApiService.dio.get('/support/tickets/$_ticketId/messages');
      final data = response.data['data'] as Map<String, dynamic>;
      setState(() {
        _messages = (data['messages'] as List).cast<Map<String, dynamic>>();
        _status = data['ticket']?['status'] as String? ?? _status;
        _reviewed = data['ticket']?['reviewed'] == true;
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
    // Only append messages belonging to this ticket
    if (data['ticketId'] != null && data['ticketId'] != _ticketId) return;
    setState(() => _messages.add(data));
    _scrollToBottom();
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();
    if (content.isEmpty || _userId == null || _status == 'closed') return;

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
      await ApiService.dio.post(
        '/support/message',
        data: {'content': content, 'ticketId': _ticketId},
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to send message')));
      }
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
    final title = _categories[_category] ?? 'Support Ticket';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: GlayaColors.berry,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          if (_status == 'resolved' || _status == 'closed')
            Container(
              width: double.infinity,
              color: const Color(0xFFFFF8E1),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                _status == 'resolved'
                    ? 'This ticket is resolved. You can still reply — it will reopen the ticket.'
                    : 'This ticket is closed.',
                style: const TextStyle(fontSize: 12, color: Color(0xFF8D6E00)),
              ),
            ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? const Center(child: Text('No messages in this ticket'))
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final message = _messages[index];
                          final isOwn = message['senderId'] == _userId;
                          return _TicketMessageBubble(
                            message: message,
                            isOwn: isOwn,
                            userName:
                                isOwn ? user?.name : 'Glaya Support',
                          );
                        },
                      ),
          ),
          if (_status == 'closed')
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
                      ticketId: _ticketId,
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
                  color: const Color(0xFF000000).withValues(alpha: 0.05),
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
                      hintText: 'Type a reply...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide:
                            const BorderSide(color: Color(0xFFEEEEEE)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide:
                            const BorderSide(color: Color(0xFFEEEEEE)),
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

class _TicketMessageBubble extends StatelessWidget {
  final Map<String, dynamic> message;
  final bool isOwn;
  final String? userName;

  const _TicketMessageBubble({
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
                        color:
                            isOwn ? Colors.white70 : const Color(0xFF000000),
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
