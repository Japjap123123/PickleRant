import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../core/constants/app_constants.dart';
import '../data/database/database_helper.dart';
import '../data/models/models.dart';
import '../data/repositories/repositories.dart';
import 'notification_service.dart';

class UnauthorizedModerationException implements Exception {
  final String message;
  const UnauthorizedModerationException([
    this.message = 'Access denied. Only court moderators and admins can perform this action.',
  ]);

  @override
  String toString() => message;
}

class ModerationDashboardCounts {
  final int pendingCount;
  final int openReportsCount;
  final int actionsThisWeekCount;

  const ModerationDashboardCounts({
    required this.pendingCount,
    required this.openReportsCount,
    required this.actionsThisWeekCount,
  });
}

class ModerationStatsData {
  final Map<String, int> rantsByMood;
  final Map<String, int> rantsByCategory;
  final List<Map<String, dynamic>> reportsPerDay;
  final List<Map<String, dynamic>> topReportedUsers;

  const ModerationStatsData({
    required this.rantsByMood,
    required this.rantsByCategory,
    required this.reportsPerDay,
    required this.topReportedUsers,
  });
}

class ModerationService {
  final DatabaseHelper _dbHelper;
  final RantRepository _rantRepository;
  final UserRepository _userRepository;
  final CommentRepository _commentRepository;
  final ReportRepository _reportRepository;
  final ModerationLogRepository _logRepository;
  final NotificationService _notificationService;
  final Uuid _uuid = const Uuid();

  ModerationService({
    DatabaseHelper? dbHelper,
    RantRepository? rantRepository,
    UserRepository? userRepository,
    CommentRepository? commentRepository,
    ReportRepository? reportRepository,
    ModerationLogRepository? logRepository,
    NotificationService? notificationService,
  })  : _dbHelper = dbHelper ?? DatabaseHelper.instance,
        _rantRepository = rantRepository ?? SqliteRantRepository(),
        _userRepository = userRepository ?? SqliteUserRepository(),
        _commentRepository = commentRepository ?? SqliteCommentRepository(),
        _reportRepository = reportRepository ?? SqliteReportRepository(),
        _logRepository = logRepository ?? SqliteModerationLogRepository(),
        _notificationService = notificationService ?? NotificationService();

  void _checkModerator(UserModel user) {
    if (!user.isModerator) {
      throw const UnauthorizedModerationException();
    }
  }

  Future<T> _runTransaction<T>(Future<T> Function(Transaction? txn) action) async {
    try {
      final db = await _dbHelper.database;
      return await db.transaction((txn) => action(txn));
    } catch (_) {
      return await action(null);
    }
  }

  /// Dashboard summary counts
  Future<ModerationDashboardCounts> getDashboardCounts(UserModel moderator) async {
    _checkModerator(moderator);
    final db = await _dbHelper.database;

    final pendingRes = await db.rawQuery("SELECT COUNT(*) as count FROM rants WHERE status = 'pending'");
    final pendingCount = Sqflite.firstIntValue(pendingRes) ?? 0;

    final openRepRes = await db.rawQuery("SELECT COUNT(*) as count FROM reports WHERE status = 'open'");
    final openReportsCount = Sqflite.firstIntValue(openRepRes) ?? 0;

    final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7)).toIso8601String();
    final actionsRes = await db.rawQuery(
      'SELECT COUNT(*) as count FROM moderation_logs WHERE created_at >= ?',
      [sevenDaysAgo],
    );
    final actionsThisWeekCount = Sqflite.firstIntValue(actionsRes) ?? 0;

    return ModerationDashboardCounts(
      pendingCount: pendingCount,
      openReportsCount: openReportsCount,
      actionsThisWeekCount: actionsThisWeekCount,
    );
  }

  /// Gets pending rants queue
  Future<List<RantModel>> getPendingQueue(UserModel moderator) async {
    _checkModerator(moderator);
    return await _rantRepository.getPendingRants(showRealAuthor: true);
  }

  /// Gets reports grouped by target item, sorted by dispute count
  Future<List<Map<String, dynamic>>> getReportsQueue(UserModel moderator) async {
    _checkModerator(moderator);
    return await _reportRepository.getReportsGroupedByTarget(status: ReportStatus.open);
  }

  /// Gets individual reports for a target item
  Future<List<ReportModel>> getReportsForItem(
    UserModel moderator,
    ReportTargetType targetType,
    String targetId,
  ) async {
    _checkModerator(moderator);
    return await _reportRepository.getReportsForTarget(targetType, targetId);
  }

  /// Approves a rant inside a single DB transaction.
  Future<void> approveRant({
    required UserModel moderator,
    required String rantId,
  }) async {
    _checkModerator(moderator);

    final rant = await _rantRepository.getRantById(rantId, showRealAuthor: true);
    if (rant == null) throw ArgumentError('Rant not found.');

    await _runTransaction((txn) async {
      // 1. Update status
      await _rantRepository.updateRantStatus(rantId, RantStatus.approved, txn: txn);

      // 2. Increment author's approved count
      await _userRepository.incrementApprovedRants(rant.authorId, txn: txn);

      // 3. Mark reports resolved if any
      await _reportRepository.updateReportsStatusForTarget(
        ReportTargetType.rant,
        rantId,
        ReportStatus.resolved,
        txn: txn,
      );

      // 4. Log moderation action
      final log = ModerationLogModel(
        id: _uuid.v4(),
        moderatorId: moderator.id,
        action: 'approve',
        targetUserId: rant.authorId,
        targetType: 'rant',
        targetId: rantId,
        reason: 'Approved for court publication',
        createdAt: DateTime.now(),
      );
      await _logRepository.logAction(log, txn: txn);
    });

    // Notify author
    await _notificationService.notifyRantApproved(
      authorId: rant.authorId,
      rantId: rant.id,
      rantTitle: rant.title,
    );
  }

  /// Removes a rant with optional strike and 3-strike suspension logic inside a single DB transaction.
  Future<void> removeRant({
    required UserModel moderator,
    required String rantId,
    required String reason,
    bool withStrike = true,
  }) async {
    _checkModerator(moderator);

    final rant = await _rantRepository.getRantById(rantId, showRealAuthor: true);
    if (rant == null) throw ArgumentError('Rant not found.');

    final author = await _userRepository.getUserById(rant.authorId);
    if (author == null) throw ArgumentError('Author not found.');

    final now = DateTime.now();

    await _runTransaction((txn) async {
      // 1. Mark rant removed with reason
      await _rantRepository.updateRantStatus(
        rantId,
        RantStatus.removed,
        removalReason: reason,
        txn: txn,
      );

      // 2. Mark any open reports as resolved
      await _reportRepository.updateReportsStatusForTarget(
        ReportTargetType.rant,
        rantId,
        ReportStatus.resolved,
        txn: txn,
      );

      // 3. Strike & Suspension logic
      if (withStrike) {
        final newStrikes = author.strikes + 1;

        if (newStrikes >= AppConstants.maxStrikesBeforeSuspension) {
          // Automatic 7-day suspension & strikes reset!
          final suspensionUntil = now.add(const Duration(days: AppConstants.suspensionDays));
          await _userRepository.updateStatus(
            author.id,
            UserStatus.suspended,
            suspendedUntil: suspensionUntil,
            txn: txn,
          );
          await _userRepository.updateStrikes(author.id, 0, txn: txn); // Reset strikes

          // Log suspension
          final suspendLog = ModerationLogModel(
            id: _uuid.v4(),
            moderatorId: moderator.id,
            action: 'suspend',
            targetUserId: author.id,
            targetType: 'user',
            targetId: author.id,
            reason: 'Received 3rd strike ($reason): automatic 7-day court suspension.',
            createdAt: now,
          );
          await _logRepository.logAction(suspendLog, txn: txn);
        } else {
          // Add strike
          await _userRepository.updateStrikes(author.id, newStrikes, txn: txn);

          // Log strike
          final strikeLog = ModerationLogModel(
            id: _uuid.v4(),
            moderatorId: moderator.id,
            action: 'strike',
            targetUserId: author.id,
            targetType: 'user',
            targetId: author.id,
            reason: 'Strike $newStrikes: $reason',
            createdAt: now,
          );
          await _logRepository.logAction(strikeLog, txn: txn);
        }
      }

      // 4. Log removal
      final removeLog = ModerationLogModel(
        id: _uuid.v4(),
        moderatorId: moderator.id,
        action: 'remove',
        targetUserId: author.id,
        targetType: 'rant',
        targetId: rantId,
        reason: reason,
        createdAt: now,
      );
      await _logRepository.logAction(removeLog, txn: txn);
    });

    // Notify author outside transaction
    await _notificationService.notifyRantRemoved(
      authorId: author.id,
      rantId: rant.id,
      rantTitle: rant.title,
      reason: reason,
      strikesAdded: withStrike ? 1 : 0,
    );

    if (withStrike) {
      final updatedStrikes = author.strikes + 1;
      if (updatedStrikes >= AppConstants.maxStrikesBeforeSuspension) {
        await _notificationService.notifySuspension(
          userId: author.id,
          untilDate: now.add(const Duration(days: AppConstants.suspensionDays)),
          reason: '3 strikes reached: $reason',
        );
      } else {
        await _notificationService.notifyStrike(
          userId: author.id,
          strikeCount: updatedStrikes,
          reason: reason,
        );
      }
    }
  }

  /// Removes a comment with optional strike inside a single DB transaction.
  Future<void> removeComment({
    required UserModel moderator,
    required String commentId,
    required String reason,
    bool withStrike = false,
  }) async {
    _checkModerator(moderator);

    final comment = await _commentRepository.getCommentById(commentId);
    if (comment == null) throw ArgumentError('Comment not found.');

    final author = await _userRepository.getUserById(comment.authorId);
    if (author == null) throw ArgumentError('Author not found.');

    final now = DateTime.now();

    await _runTransaction((txn) async {
      await _commentRepository.updateCommentStatus(commentId, CommentStatus.removed, txn: txn);

      await _reportRepository.updateReportsStatusForTarget(
        ReportTargetType.comment,
        commentId,
        ReportStatus.resolved,
        txn: txn,
      );

      if (withStrike) {
        final newStrikes = author.strikes + 1;
        if (newStrikes >= AppConstants.maxStrikesBeforeSuspension) {
          final suspensionUntil = now.add(const Duration(days: AppConstants.suspensionDays));
          await _userRepository.updateStatus(
            author.id,
            UserStatus.suspended,
            suspendedUntil: suspensionUntil,
            txn: txn,
          );
          await _userRepository.updateStrikes(author.id, 0, txn: txn);
        } else {
          await _userRepository.updateStrikes(author.id, newStrikes, txn: txn);
        }
      }

      final removeLog = ModerationLogModel(
        id: _uuid.v4(),
        moderatorId: moderator.id,
        action: 'remove_comment',
        targetUserId: author.id,
        targetType: 'comment',
        targetId: commentId,
        reason: reason,
        createdAt: now,
      );
      await _logRepository.logAction(removeLog, txn: txn);
    });

    await _notificationService.notifyStrike(
      userId: author.id,
      strikeCount: withStrike ? 1 : 0,
      reason: 'Comment removed: $reason',
    );
  }

  /// Warns a user directly.
  Future<void> warnUser({
    required UserModel moderator,
    required String targetUserId,
    required String reason,
    String? targetType,
    String? targetId,
  }) async {
    _checkModerator(moderator);

    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      final log = ModerationLogModel(
        id: _uuid.v4(),
        moderatorId: moderator.id,
        action: 'warn',
        targetUserId: targetUserId,
        targetType: targetType,
        targetId: targetId,
        reason: reason,
        createdAt: DateTime.now(),
      );
      await _logRepository.logAction(log, txn: txn);
    });

    await _notificationService.notifyStrike(
      userId: targetUserId,
      strikeCount: 1,
      reason: reason,
    );
  }

  /// Dismisses all open reports on an item.
  Future<void> dismissReports({
    required UserModel moderator,
    required ReportTargetType targetType,
    required String targetId,
    String? reason,
  }) async {
    _checkModerator(moderator);

    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      await _reportRepository.updateReportsStatusForTarget(
        targetType,
        targetId,
        ReportStatus.dismissed,
        txn: txn,
      );

      final log = ModerationLogModel(
        id: _uuid.v4(),
        moderatorId: moderator.id,
        action: 'dismiss_reports',
        targetUserId: moderator.id,
        targetType: targetType.toMap(),
        targetId: targetId,
        reason: reason ?? 'Reports dismissed as non-violating.',
        createdAt: DateTime.now(),
      );
      await _logRepository.logAction(log, txn: txn);
    });
  }

  /// Fetches moderation audit logs.
  Future<List<ModerationLogModel>> getModerationLogs(UserModel moderator, {int limit = 50, int offset = 0}) async {
    _checkModerator(moderator);
    return await _logRepository.getAllLogs(limit: limit, offset: offset);
  }

  /// Aggregates moderation statistics for fl_chart.
  Future<ModerationStatsData> getModerationStats(UserModel moderator) async {
    _checkModerator(moderator);

    final rantsByMood = await _rantRepository.getRantCountsByMood();
    final rantsByCategory = await _rantRepository.getRantCountsByCategory();
    final reportsPerDay = await _reportRepository.getReportsPerDay(days: 7);
    final topReportedUsers = await _reportRepository.getTopReportedUsers(limit: 5);

    return ModerationStatsData(
      rantsByMood: rantsByMood,
      rantsByCategory: rantsByCategory,
      reportsPerDay: reportsPerDay,
      topReportedUsers: topReportedUsers,
    );
  }
}
