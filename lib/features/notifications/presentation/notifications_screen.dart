import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../shared/services/api_service.dart';
import '../../../../shared/providers/notification_provider.dart';
import '../../../../shared/providers/chat_bubble_provider.dart';
import '../../../../shared/theme/colors.dart';
import '../../../../shared/theme/text_styles.dart';
import '../../../../shared/widgets/notification_actions.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    try {
      final response = await ApiService.dio.get('/notifications');
      setState(() => _notifications =
          (response.data['data'] as List).cast<Map<String, dynamic>>());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed to load notifications: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markAsRead(String id) async {
    try {
      await ApiService.dio.put('/notifications/$id/read');
      ref.read(notificationCountProvider.notifier).refresh();
      await _loadNotifications();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to mark as read: ${e.toString()}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _notifications.length,
              itemBuilder: (context, index) {
                final notification = _notifications[index];
                final read = notification['read'] as bool;
                final createdAt =
                    DateTime.parse(notification['createdAt'] as String);
                return ListTile(
                  tileColor:
                      read ? null : GlayaColors.berry.withValues(alpha: 0.05),
                  leading: CircleAvatar(
                    backgroundColor: GlayaColors.berry,
                    child: Icon(
                      _iconForType(notification['type'] as String),
                      color: Colors.white,
                    ),
                  ),
                  title: Text(
                    notification['title'] ?? 'Notification',
                    style: GlayaTextStyles.titleMedium(
                      color: read ? Color(0xFF000000) : GlayaColors.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    '${notification['body'] ?? ''}\n${DateFormat('MMM d, h:mm a').format(createdAt)}',
                    style: GlayaTextStyles.bodySmall(),
                  ),
                  isThreeLine: true,
                  onTap: () {
                    final type = notification['type'] as String?;
                    final isChat = type?.contains('chat') == true ||
                        type?.contains('message') == true;
                    if (isChat) {
                      // Restore a dismissed bubble immediately,
                      // then refresh its data in the background
                      final notifier = ref.read(chatBubbleProvider.notifier);
                      notifier.undismiss();
                      ApiService.dio.get('/chats/list').then((resp) {
                        final rooms = (resp.data['data'] as List)
                            .cast<Map<String, dynamic>>();
                        notifier.updateFromChatList(rooms);
                      }).catchError((_) {});
                    }
                    _markAsRead(notification['id'] as String);
                    if (mounted) {
                      openNotificationTarget(context, notification);
                    }
                  },
                );
              },
            ),
    );
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'booking':
        return Icons.calendar_today;
      case 'payment':
        return Icons.payment;
      case 'chat':
        return Icons.chat;
      case 'alert':
        return Icons.warning;
      case 'reminder':
        return Icons.alarm;
      case 'announcement':
        return Icons.campaign;
      default:
        return Icons.notifications;
    }
  }
}
