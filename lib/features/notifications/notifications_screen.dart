import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/router/route_names.dart';
import '../../core/utils/date_formatter.dart';
import '../../data/models/models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/loading_shimmer.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _fetchNotifications();
      }
    });
  }

  void _fetchNotifications() {
    final user = context.read<AuthProvider>().currentUser;
    if (user != null) {
      context.read<NotificationProvider>().loadNotifications(user.id);
    }
  }

  void _handleTapNotification(AppNotificationModel notif, String userId) async {
    final notifProvider = context.read<NotificationProvider>();

    if (!notif.isRead) {
      await notifProvider.markAsRead(notif.id, userId);
    }

    if (!mounted) return;

    // Deep link to rant if present
    if (notif.relatedRantId != null && notif.relatedRantId!.isNotEmpty) {
      context.pushNamed(
        RouteNames.rantDetail,
        pathParameters: {'id': notif.relatedRantId!},
      );
    } else if (notif.type == NotificationType.strike || notif.type == NotificationType.suspension) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: Icon(
            notif.type == NotificationType.suspension ? Icons.gavel_rounded : Icons.warning_amber_rounded,
            color: AppColors.dangerRed,
            size: 36,
          ),
          title: Text(
            notif.type == NotificationType.suspension ? 'Court Suspension Notice' : 'Court Warning Notice',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text(
            notif.message,
            style: const TextStyle(fontSize: 14, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Understood'),
            ),
          ],
        ),
      );
    }
  }

  Widget _getIconForType(NotificationType type) {
    switch (type) {
      case NotificationType.reaction:
        return const Icon(Icons.thumb_up_alt_rounded, color: AppColors.ballYellowDark, size: 20);
      case NotificationType.comment:
      case NotificationType.reply:
        return const Icon(Icons.chat_bubble_rounded, color: AppColors.infoBlue, size: 20);
      case NotificationType.rantApproved:
        return const Icon(Icons.check_circle_rounded, color: AppColors.pickleballGreen, size: 20);
      case NotificationType.rantRemoved:
        return const Icon(Icons.remove_circle_outline_rounded, color: AppColors.dangerRed, size: 20);
      case NotificationType.strike:
      case NotificationType.warning:
        return const Icon(Icons.warning_amber_rounded, color: AppColors.dangerRed, size: 20);
      case NotificationType.suspension:
        return const Icon(Icons.gavel_rounded, color: AppColors.dangerRed, size: 20);
      case NotificationType.system:
        return const Icon(Icons.notifications_active_rounded, color: AppColors.pickleballGreen, size: 20);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final user = context.watch<AuthProvider>().currentUser;
    final notifProvider = context.watch<NotificationProvider>();
    final notifications = notifProvider.notifications;
    final isLoading = notifProvider.isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (notifications.any((n) => !n.isRead) && user != null)
            TextButton.icon(
              icon: const Icon(Icons.done_all_rounded, size: 18),
              label: const Text('Mark all read'),
              onPressed: () => notifProvider.markAllAsRead(user.id),
            ),
        ],
      ),
      body: user == null
          ? const Center(
              child: EmptyState(
                icon: Icons.notifications_off_outlined,
                title: 'Sign In Required',
                message: 'Sign in to receive reactions, replies, and court updates.',
              ),
            )
          : RefreshIndicator(
              onRefresh: () async => _fetchNotifications(),
              color: AppColors.pickleballGreen,
              child: isLoading
                  ? ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: 5,
                      itemBuilder: (_, _) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: LoadingShimmer.card(height: 80),
                      ),
                    )
                  : notifProvider.errorMessage != null && notifications.isEmpty
                      ? Center(
                          child: EmptyState(
                            icon: Icons.wifi_off_rounded,
                            title: notifProvider.errorMessage!,
                            message: 'Unable to load notifications right now.',
                            actionLabel: 'Retry',
                            onActionPressed: _fetchNotifications,
                          ),
                        )
                      : notifications.isEmpty
                      ? const Center(
                          child: EmptyState(
                            icon: Icons.notifications_none_rounded,
                            title: 'No Court Alerts',
                            message: "You're all caught up! Reactions, comments, approvals, and court updates will appear here.",
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          itemCount: notifications.length,
                          itemBuilder: (context, index) {
                            final notif = notifications[index];
                            final hasLink = notif.relatedRantId != null && notif.relatedRantId!.isNotEmpty;

                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(
                                  color: notif.isRead
                                      ? Colors.transparent
                                      : AppColors.pickleballGreen.withValues(alpha: 0.4),
                                  width: notif.isRead ? 0 : 1.2,
                                ),
                              ),
                              color: notif.isRead
                                  ? (isDark ? theme.cardColor : Colors.white)
                                  : (isDark
                                      ? const Color(0xFF1E2A22)
                                      : const Color(0xFFF0F7F2)),
                              elevation: notif.isRead ? 0.5 : 2,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => _handleTapNotification(notif, user.id),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Icon container
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: isDark ? Colors.grey[850] : Colors.grey[100],
                                          shape: BoxShape.circle,
                                        ),
                                        child: _getIconForType(notif.type),
                                      ),
                                      const SizedBox(width: 14),

                                      // Content
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    DateFormatter.timeAgo(notif.createdAt),
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: Colors.grey[500],
                                                    ),
                                                  ),
                                                ),
                                                if (!notif.isRead)
                                                  Container(
                                                    width: 8,
                                                    height: 8,
                                                    decoration: const BoxDecoration(
                                                      color: AppColors.pickleballGreen,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              notif.message,
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: notif.isRead ? FontWeight.w500 : FontWeight.w700,
                                                height: 1.35,
                                              ),
                                            ),
                                            if (hasLink) ...[
                                              const SizedBox(height: 6),
                                              Row(
                                                children: const [
                                                  Text(
                                                    'Tap to view rant',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w700,
                                                      color: AppColors.pickleballGreen,
                                                    ),
                                                  ),
                                                  SizedBox(width: 4),
                                                  Icon(
                                                    Icons.arrow_forward_rounded,
                                                    size: 12,
                                                    color: AppColors.pickleballGreen,
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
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
