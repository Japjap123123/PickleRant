import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:uuid/uuid.dart';
import '../core/constants/app_constants.dart';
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
  final RantRepository _rantRepository;
  final UserRepository _userRepository;
  final CommentRepository _commentRepository;
  final ReportRepository _reportRepository;
  final ModerationLogRepository _logRepository;
  final NotificationService _notificationService;
  final Uuid _uuid = const Uuid();

  ModerationService({
    RantRepository? rantRepository,
    UserRepository? userRepository,
    CommentRepository? commentRepository,
    ReportRepository? reportRepository,
    ModerationLogRepository? logRepository,
    NotificationService? notificationService,
  })  : _rantRepository = rantRepository ?? SupabaseRantRepository(),
        _userRepository = userRepository ?? SupabaseUserRepository(),
        _commentRepository = commentRepository ?? SupabaseCommentRepository(),
        _reportRepository = reportRepository ?? SupabaseReportRepository(),
        _logRepository = logRepository ?? SupabaseModerationLogRepository(),
        _notificationService = notificationService ?? NotificationService();

  sb.SupabaseClient? get _supabaseClient {
    try {
      return sb.Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  bool get _useSupabaseRpc =>
      _rantRepository is SupabaseRantRepository && _supabaseClient != null;

  void _checkModerator(UserModel user) {
    if (!user.isModerator) {
      throw const UnauthorizedModerationException();
    }
  }

  /// Dashboard summary counts
  Future<ModerationDashboardCounts> getDashboardCounts(UserModel moderator) async {
    _checkModerator(moderator);

    if (_useSupabaseRpc) {
      final res = await _supabaseClient!.rpc('get_moderation_dashboard_counts');
      final map = Map<String, dynamic>.from(res as Map);
      return ModerationDashboardCounts(
        pendingCount: (map['pending_count'] as num?)?.toInt() ?? 0,
        openReportsCount: (map['open_reports_count'] as num?)?.toInt() ?? 0,
        actionsThisWeekCount: (map['actions_this_week_count'] as num?)?.toInt() ?? 0,
      );
    }

    final pending = await _rantRepository.getPendingRants();
    final openReports = await _reportRepository.getOpenReportCount();
    final logs = await _logRepository.getAllLogs();

    return ModerationDashboardCounts(
      pendingCount: pending.length,
      openReportsCount: openReports,
      actionsThisWeekCount: logs.length,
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

  /// Approves a rant via `approve_rant` RPC on Supabase.
  Future<void> approveRant({
    required UserModel moderator,
    required String rantId,
  }) async {
    _checkModerator(moderator);

    if (_useSupabaseRpc) {
      await _supabaseClient!.rpc('approve_rant', params: {'p_rant_id': rantId});
      return;
    }

    final rant = await _rantRepository.getRantById(rantId, showRealAuthor: true);
    if (rant == null) throw ArgumentError('Rant not found.');

    await _rantRepository.updateRantStatus(rantId, RantStatus.approved);
    await _userRepository.incrementApprovedRants(rant.authorId);
    await _reportRepository.updateReportsStatusForTarget(
      ReportTargetType.rant,
      rantId,
      ReportStatus.resolved,
    );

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
    await _logRepository.logAction(log);

    await _notificationService.notifyRantApproved(
      authorId: rant.authorId,
      rantId: rant.id,
      rantTitle: rant.title,
    );
  }

  /// Removes a rant with optional strike and 3-strike suspension logic via `remove_rant` RPC.
  Future<void> removeRant({
    required UserModel moderator,
    required String rantId,
    required String reason,
    bool withStrike = true,
  }) async {
    _checkModerator(moderator);

    if (_useSupabaseRpc) {
      await _supabaseClient!.rpc('remove_rant', params: {
        'p_rant_id': rantId,
        'p_reason': reason,
        'p_with_strike': withStrike,
      });
      return;
    }

    final rant = await _rantRepository.getRantById(rantId, showRealAuthor: true);
    if (rant == null) throw ArgumentError('Rant not found.');

    final author = await _userRepository.getUserById(rant.authorId);
    if (author == null) throw ArgumentError('Author not found.');

    final now = DateTime.now();

    await _rantRepository.updateRantStatus(
      rantId,
      RantStatus.removed,
      removalReason: reason,
    );

    await _reportRepository.updateReportsStatusForTarget(
      ReportTargetType.rant,
      rantId,
      ReportStatus.resolved,
    );

    if (withStrike) {
      final newStrikes = author.strikes + 1;

      if (newStrikes >= AppConstants.maxStrikesBeforeSuspension) {
        final suspensionUntil = now.add(const Duration(days: AppConstants.suspensionDays));
        await _userRepository.updateStatus(
          author.id,
          UserStatus.suspended,
          suspendedUntil: suspensionUntil,
        );
        await _userRepository.updateStrikes(author.id, 0);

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
        await _logRepository.logAction(suspendLog);
      } else {
        await _userRepository.updateStrikes(author.id, newStrikes);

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
        await _logRepository.logAction(strikeLog);
      }
    }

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
    await _logRepository.logAction(removeLog);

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

  /// Removes a comment with optional strike via `remove_comment` RPC.
  Future<void> removeComment({
    required UserModel moderator,
    required String commentId,
    required String reason,
    bool withStrike = false,
  }) async {
    _checkModerator(moderator);

    if (_useSupabaseRpc) {
      await _supabaseClient!.rpc('remove_comment', params: {
        'p_comment_id': commentId,
        'p_reason': reason,
        'p_with_strike': withStrike,
      });
      return;
    }

    final comment = await _commentRepository.getCommentById(commentId);
    if (comment == null) throw ArgumentError('Comment not found.');

    final author = await _userRepository.getUserById(comment.authorId);
    if (author == null) throw ArgumentError('Author not found.');

    final now = DateTime.now();

    await _commentRepository.updateCommentStatus(commentId, CommentStatus.removed);

    await _reportRepository.updateReportsStatusForTarget(
      ReportTargetType.comment,
      commentId,
      ReportStatus.resolved,
    );

    if (withStrike) {
      final newStrikes = author.strikes + 1;
      if (newStrikes >= AppConstants.maxStrikesBeforeSuspension) {
        final suspensionUntil = now.add(const Duration(days: AppConstants.suspensionDays));
        await _userRepository.updateStatus(
          author.id,
          UserStatus.suspended,
          suspendedUntil: suspensionUntil,
        );
        await _userRepository.updateStrikes(author.id, 0);
      } else {
        await _userRepository.updateStrikes(author.id, newStrikes);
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
    await _logRepository.logAction(removeLog);

    await _notificationService.notifyStrike(
      userId: author.id,
      strikeCount: withStrike ? 1 : 0,
      reason: 'Comment removed: $reason',
    );
  }

  /// Warns a user directly via `warn_user` RPC.
  Future<void> warnUser({
    required UserModel moderator,
    required String targetUserId,
    required String reason,
    String? targetType,
    String? targetId,
  }) async {
    _checkModerator(moderator);

    if (_useSupabaseRpc) {
      await _supabaseClient!.rpc('warn_user', params: {
        'p_target_user_id': targetUserId,
        'p_reason': reason,
        'p_target_type': targetType ?? 'user',
        'p_target_id': targetId,
      });
      return;
    }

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
    await _logRepository.logAction(log);

    await _notificationService.notifyStrike(
      userId: targetUserId,
      strikeCount: 1,
      reason: reason,
    );
  }

  /// Dismisses all open reports on an item via `dismiss_reports` RPC.
  Future<void> dismissReports({
    required UserModel moderator,
    required ReportTargetType targetType,
    required String targetId,
    String? reason,
  }) async {
    _checkModerator(moderator);

    if (_useSupabaseRpc) {
      await _supabaseClient!.rpc('dismiss_reports', params: {
        'p_target_type': targetType.toMap(),
        'p_target_id': targetId,
        'p_reason': reason,
      });
      return;
    }

    await _reportRepository.updateReportsStatusForTarget(
      targetType,
      targetId,
      ReportStatus.dismissed,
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
    await _logRepository.logAction(log);
  }

  /// Fetches moderation audit logs.
  Future<List<ModerationLogModel>> getModerationLogs(UserModel moderator, {int limit = 50, int offset = 0}) async {
    _checkModerator(moderator);
    return await _logRepository.getAllLogs(limit: limit, offset: offset);
  }

  /// Aggregates moderation statistics for fl_chart via `get_moderation_stats` RPC.
  Future<ModerationStatsData> getModerationStats(UserModel moderator) async {
    _checkModerator(moderator);

    if (_useSupabaseRpc) {
      final res = await _supabaseClient!.rpc('get_moderation_stats', params: {
        'p_days': 7,
        'p_top_limit': 5,
      });
      final data = Map<String, dynamic>.from(res as Map);

      final rawByMood = data['rants_by_mood'] is Map
          ? Map<String, dynamic>.from(data['rants_by_mood'] as Map)
          : <String, dynamic>{};
      final rantsByMood = rawByMood.map((k, v) => MapEntry(k, (v as num).toInt()));

      final rawByCategory = data['rants_by_category'] is Map
          ? Map<String, dynamic>.from(data['rants_by_category'] as Map)
          : <String, dynamic>{};
      final rantsByCategory = rawByCategory.map((k, v) => MapEntry(k, (v as num).toInt()));

      final rawPerDay = data['reports_per_day'] is List
          ? (data['reports_per_day'] as List)
          : const [];
      final reportsPerDay = rawPerDay
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      final rawTopUsers = data['top_reported_users'] is List
          ? (data['top_reported_users'] as List)
          : const [];
      final topReportedUsers = rawTopUsers
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      return ModerationStatsData(
        rantsByMood: rantsByMood,
        rantsByCategory: rantsByCategory,
        reportsPerDay: reportsPerDay,
        topReportedUsers: topReportedUsers,
      );
    }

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
