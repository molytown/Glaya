import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../shared/services/api_service.dart';
import '../../../../shared/theme/colors.dart';
import '../../../../shared/providers/notification_provider.dart';
import '../../../../shared/providers/chat_bubble_provider.dart';
import 'notification_actions.dart';
import 'notification_avatar.dart';

class NotificationPopup extends ConsumerStatefulWidget {
  final VoidCallback onClose;

  /// Context outside the dialog route — used for navigation after [onClose]
  /// pops the dialog (the popup's own context is deactivated by then).
  final BuildContext? actionContext;

  const NotificationPopup({super.key, required this.onClose, this.actionContext});

  @override
  ConsumerState<NotificationPopup> createState() => _NotificationPopupState();
}

class _NotificationPopupState extends ConsumerState<NotificationPopup> {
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
      // Silently fail for popup
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markAllAsRead() async {
    try {
      await ApiService.dio.put('/notifications/read-all');
      ref.read(notificationCountProvider.notifier).refresh();
      await _loadNotifications();
    } catch (e) {
      // Silently fail
    }
  }

  Future<void> _markAsRead(String id) async {
    try {
      await ApiService.dio.put('/notifications/$id/read');
      // Refresh the notification count provider
      ref.read(notificationCountProvider.notifier).refresh();
      await _loadNotifications();
    } catch (e) {
      // Silently fail
    }
  }

  Future<void> _deleteNotification(String id) async {
    try {
      await ApiService.dio.delete('/notifications/$id');
      ref.read(notificationCountProvider.notifier).refresh();
      await _loadNotifications();
    } catch (e) {
      // Silently fail
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 350,
      height: 450,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF000000).withValues(alpha: 0.15),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: GlayaColors.vibrantPink.withValues(alpha: 0.05),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                const Text(
                  'Notifications',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
                const Spacer(),
                if (_notifications.any((n) => !(n['read'] as bool? ?? true)))
                  TextButton(
                    onPressed: _markAllAsRead,
                    child: Text(
                      'Mark all',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: GlayaColors.vibrantPink,
                      ),
                    ),
                  ),
                TextButton(
                  onPressed: () {
                    widget.onClose();
                    // The popup's own context is deactivated once onClose
                    // pops the dialog — navigate via the outside context.
                    final ctx = widget.actionContext;
                    if (ctx != null && ctx.mounted) {
                      ctx.push('/notifications');
                    }
                  },
                  child: Text(
                    'See All',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: GlayaColors.vibrantPink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Content
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                        color: GlayaColors.vibrantPink))
                : _notifications.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.notifications_none,
                                size: 48, color: Colors.grey),
                            SizedBox(height: 12),
                            Text(
                              'No notifications',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(8),
                        itemCount: _notifications.length > 5
                            ? 5
                            : _notifications.length,
                        itemBuilder: (context, index) {
                          final notification = _notifications[index];
                          final read = notification['read'] as bool;
                          final createdAt = DateTime.parse(
                              notification['createdAt'] as String);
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
                            child: _NotificationItem(
                              notification: notification,
                              read: read,
                              createdAt: createdAt,
                              onTap: () {
                                final type = notification['type'] as String?;
                                final isChat = type?.contains('chat') == true ||
                                    type?.contains('message') == true;
                                if (isChat) {
                                  // Restore a dismissed bubble immediately,
                                  // then refresh its data in the background
                                  final notifier =
                                      ref.read(chatBubbleProvider.notifier);
                                  notifier.undismiss();
                                  _markAsRead(notificationId);
                                  ApiService.dio.get('/chats/list').then((resp) {
                                    final rooms = (resp.data['data'] as List)
                                        .cast<Map<String, dynamic>>();
                                    notifier.updateFromChatList(rooms);
                                  }).catchError((_) {});
                                } else {
                                  _markAsRead(notificationId);
                                }
                                widget.onClose();
                                // Use a context outside the dialog — the
                                // popup's own context is deactivated by onClose
                                final actionCtx =
                                    widget.actionContext ?? context;
                                openNotificationTarget(actionCtx, notification);
                              },
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _NotificationItem extends StatelessWidget {
  final Map<String, dynamic> notification;
  final bool read;
  final DateTime createdAt;
  final VoidCallback onTap;

  const _NotificationItem({
    required this.notification,
    required this.read,
    required this.createdAt,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: read ? null : GlayaColors.vibrantPink.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          dense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          leading: NotificationAvatar(
            notification: notification,
            size: 40,
            backgroundColor:
                read ? Colors.grey.shade200 : GlayaColors.vibrantPink,
            iconColor: read ? Colors.grey : Colors.white,
          ),
          title: Text(
            notification['title'] ?? 'Notification',
            style: TextStyle(
              fontSize: 13,
              fontWeight: read ? FontWeight.w500 : FontWeight.w700,
              color: read ? const Color(0xFF000000) : const Color(0xFF1A1A1A),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                notification['body'] ?? '',
                style: const TextStyle(fontSize: 11, color: Color(0xFF000000)),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                DateFormat('MMM d, h:mm a').format(createdAt),
                style: const TextStyle(fontSize: 10, color: Color(0xFFAAAAAA)),
              ),
            ],
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}
