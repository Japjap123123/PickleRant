import 'package:uuid/uuid.dart';
import '../data/models/models.dart';
import '../data/repositories/notification_repository.dart';

class NotificationService {
  final NotificationRepository _notificationRepository;
  final Uuid _uuid = const Uuid();

  NotificationService({NotificationRepository? notificationRepository})
      : _notificationRepository = notificationRepository ?? SupabaseNotificationRepository();

  Future<void> notifyReaction({
    required String rantAuthorId,
    required String reactorUsername,
    required String rantId,
    required String rantTitle,
    required ReactionType reactionType,
  }) async {
    final notif = AppNotificationModel(
      id: _uuid.v4(),
      userId: rantAuthorId,
      type: NotificationType.reaction,
      message: '$reactorUsername reacted to your rant: "$rantTitle"',
      relatedRantId: rantId,
      createdAt: DateTime.now(),
    );
    await _notificationRepository.createNotification(notif);
  }

  Future<void> notifyComment({
    required String rantAuthorId,
    required String commenterUsername,
    required String rantId,
    required String rantTitle,
    required String commentSnippet,
  }) async {
    final notif = AppNotificationModel(
      id: _uuid.v4(),
      userId: rantAuthorId,
      type: NotificationType.comment,
      message: '$commenterUsername commented on "$rantTitle": "$commentSnippet"',
      relatedRantId: rantId,
      createdAt: DateTime.now(),
    );
    await _notificationRepository.createNotification(notif);
  }

  Future<void> notifyReply({
    required String parentAuthorId,
    required String replierUsername,
    required String rantId,
    required String replySnippet,
  }) async {
    final notif = AppNotificationModel(
      id: _uuid.v4(),
      userId: parentAuthorId,
      type: NotificationType.reply,
      message: '$replierUsername replied to your comment: "$replySnippet"',
      relatedRantId: rantId,
      createdAt: DateTime.now(),
    );
    await _notificationRepository.createNotification(notif);
  }

  Future<void> notifyRantApproved({
    required String authorId,
    required String rantId,
    required String rantTitle,
  }) async {
    final notif = AppNotificationModel(
      id: _uuid.v4(),
      userId: authorId,
      type: NotificationType.rantApproved,
      message: 'Your rant "$rantTitle" was approved by court moderators and is now LIVE!',
      relatedRantId: rantId,
      createdAt: DateTime.now(),
    );
    await _notificationRepository.createNotification(notif);
  }

  Future<void> notifyRantRemoved({
    required String authorId,
    required String rantId,
    required String rantTitle,
    required String reason,
    required int strikesAdded,
  }) async {
    final strikeMsg = strikesAdded > 0
        ? ' ($strikesAdded strike${strikesAdded > 1 ? 's' : ''} added to your record)'
        : '';
    final notif = AppNotificationModel(
      id: _uuid.v4(),
      userId: authorId,
      type: NotificationType.rantRemoved,
      message: 'Your rant "$rantTitle" was removed by court moderators$strikeMsg. Reason: $reason',
      relatedRantId: rantId,
      createdAt: DateTime.now(),
    );
    await _notificationRepository.createNotification(notif);
  }

  Future<void> notifyStrike({
    required String userId,
    required int strikeCount,
    required String reason,
  }) async {
    String msg;
    if (strikeCount == 1) {
      msg = 'Court warning: You have received your 1st strike ($reason). Please adhere to pickleball guidelines.';
    } else if (strikeCount == 2) {
      msg = 'FINAL WARNING: You have received strike 2 ($reason). A 3rd strike will result in a 7-day court suspension!';
    } else {
      msg = 'Strike $strikeCount issued ($reason). Automatic 7-day court suspension initiated.';
    }

    final notif = AppNotificationModel(
      id: _uuid.v4(),
      userId: userId,
      type: NotificationType.strike,
      message: msg,
      createdAt: DateTime.now(),
    );
    await _notificationRepository.createNotification(notif);
  }

  Future<void> notifySuspension({
    required String userId,
    required DateTime untilDate,
    required String reason,
  }) async {
    final notif = AppNotificationModel(
      id: _uuid.v4(),
      userId: userId,
      type: NotificationType.suspension,
      message: 'Account suspended until ${untilDate.toLocal().toString().split('.')[0]}. You may read rants but cannot post or comment ($reason).',
      createdAt: DateTime.now(),
    );
    await _notificationRepository.createNotification(notif);
  }

  Future<void> notifyRoleChanged({
    required String userId,
    required UserRole newRole,
    String? reason,
  }) async {
    final notif = AppNotificationModel(
      id: _uuid.v4(),
      userId: userId,
      type: NotificationType.system,
      message: 'Your Picklerant court role has been updated to ${newRole.name.toUpperCase()}.${reason != null ? " Reason: $reason" : ""}',
      createdAt: DateTime.now(),
    );
    await _notificationRepository.createNotification(notif);
  }

  Future<void> notifyUnsuspended({
    required String userId,
    String? reason,
  }) async {
    final notif = AppNotificationModel(
      id: _uuid.v4(),
      userId: userId,
      type: NotificationType.system,
      message: 'Your court suspension has been lifted by an administrator! Welcome back to the court.${reason != null ? " Note: $reason" : ""}',
      createdAt: DateTime.now(),
    );
    await _notificationRepository.createNotification(notif);
  }

  Future<void> notifyBanned({
    required String userId,
    required String reason,
  }) async {
    final notif = AppNotificationModel(
      id: _uuid.v4(),
      userId: userId,
      type: NotificationType.system,
      message: 'Your account has been permanently banned from Picklerant for community violations. Reason: $reason',
      createdAt: DateTime.now(),
    );
    await _notificationRepository.createNotification(notif);
  }

  Future<List<AppNotificationModel>> getUserNotifications(
    String userId, {
    int limit = 50,
    int offset = 0,
  }) async {
    return await _notificationRepository.getUserNotifications(userId, limit: limit, offset: offset);
  }

  Future<int> getUnreadCount(String userId) async {
    return await _notificationRepository.getUnreadCount(userId);
  }

  Future<void> markAsRead(String notificationId) async {
    await _notificationRepository.markAsRead(notificationId);
  }

  Future<void> markAllAsRead(String userId) async {
    await _notificationRepository.markAllAsRead(userId);
  }
}
