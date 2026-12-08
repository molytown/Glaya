import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../shared/services/api_service.dart';
import '../../../../shared/providers/notification_provider.dart';
import '../../../../shared/providers/chat_bubble_provider.dart';
import '../../../../shared/theme/colors.dart';
import '../../../../shared/theme/text_styles.dart';
import '../../../../shared/widgets/notification_actions.dart';
import '../../../../shared/widgets/notification_avatar.dart';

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

  Future<void> _deleteNotification(String id) async {
    try {
      await ApiService.dio.delete('/notifications/$id');
      ref.read(notificationCountProvider.notifier).refresh();
      await _loadNotifications();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete notification: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _deleteAllNotifications() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete All Notifications'),
        content: const Text('Are you sure you want to delete all notifications? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete All', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ApiService.dio.delete('/notifications/all');
        ref.read(notificationCountProvider.notifier).refresh();
        await _loadNotifications();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('All notifications deleted')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete all notifications: ${e.toString()}')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (_notifications.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              onPressed: _deleteAllNotifications,
              tooltip: 'Delete All',
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _notifications.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.notifications_none, size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text('No notifications', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                )
              : ListView.builder(
              itemCount: _notifications.length,
              itemBuilder: (context, index) {
                final notification = _notifications[index];
                final read = notification['read'] as bool;
                final createdAt =
                    DateTime.parse(notification['createdAt'] as String);
                final notificationId = notification['id'] as String;
                return Dismissible(
                  key: Key(notificationId),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: Colors.red,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  confirmDismiss: (direction) async {
                    return await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Delete Notification'),
                        content: const Text('Are you sure you want to delete this notification?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(false),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(true),
                            child: const Text('Delete', style: TextStyle(color: Colors.red)),
                          ),
                        ],
                      ),
                    ) ?? false;
                  },
                  onDismissed: (direction) {
                    _deleteNotification(notificationId);
                  },
                  child: ListTile(
                    tileColor:
                        read ? null : GlayaColors.berry.withValues(alpha: 0.05),
                    leading: NotificationAvatar(notification: notification),
                    title: Text(
                      notification['title'] ?? 'Notification',
                      style: GlayaTextStyles.titleMedium(
                        color: read ? const Color(0xFF000000) : GlayaColors.textPrimary,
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
                      _markAsRead(notificationId);
                      if (mounted) {
                        openNotificationTarget(context, notification);
                      }
                    },
                  ),
                );
              },
            ),
    );
  }
}
