import 'package:flutter_test/flutter_test.dart';
import 'package:picklerant/data/models/models.dart';
import 'package:picklerant/data/repositories/repositories.dart';
import 'package:picklerant/services/moderation_service.dart';
import 'package:picklerant/services/notification_service.dart';
import 'package:sqflite/sqflite.dart';

class FakeUserRepository implements UserRepository {
  final Map<String, UserModel> users = {};

  @override
  Future<UserModel?> getUserById(String id) async => users[id];
  @override
  Future<UserModel?> getUserByEmail(String email) async => null;
  @override
  Future<UserModel?> getUserByUsername(String username) async => null;
  @override
  Future<void> createUser(UserModel user, {Transaction? txn}) async => users[user.id] = user;
  @override
  Future<void> updateUser(UserModel user, {Transaction? txn}) async => users[user.id] = user;
  @override
  Future<List<UserModel>> getAllUsers({String? query, UserRole? role, UserStatus? status, int limit = 50, int offset = 0}) async => users.values.toList();
  @override
  Future<void> updateStrikes(String userId, int strikes, {Transaction? txn}) async {
    final u = users[userId];
    if (u != null) {
      users[userId] = u.copyWith(strikes: strikes);
    }
  }
  @override
  Future<void> updateStatus(String userId, UserStatus status, {DateTime? suspendedUntil, Transaction? txn}) async {
    final u = users[userId];
    if (u != null) {
      users[userId] = u.copyWith(status: status, suspendedUntil: suspendedUntil, clearSuspendedUntil: suspendedUntil == null);
    }
  }
  @override
  Future<void> updateRole(String userId, UserRole role, {Transaction? txn}) async {}
  @override
  Future<void> incrementApprovedRants(String userId, {Transaction? txn}) async {
    final u = users[userId];
    if (u != null) {
      users[userId] = u.copyWith(approvedRantCount: u.approvedRantCount + 1);
    }
  }
  @override
  Future<int> getUserCount() async => users.length;
}

class FakeRantRepository implements RantRepository {
  final Map<String, RantModel> rants = {};

  @override
  Future<RantModel?> getRantById(String id, {String? currentUserId, bool showRealAuthor = false}) async => rants[id];
  @override
  Future<List<RantModel>> getFeed({String? currentUserId, MoodTag? mood, RantCategory? category, RantSort sort = RantSort.newest, int limit = 10, int offset = 0, bool showRealAuthor = false}) async => [];
  @override
  Future<RantModel?> getRantOfTheWeek({String? currentUserId, bool showRealAuthor = false}) async => null;
  @override
  Future<List<RantModel>> searchRants({required String query, String? currentUserId, MoodTag? mood, RantCategory? category, String? courtName, SkillLevel? authorSkillLevel, int? minIntensity, int? maxIntensity, int limit = 20, int offset = 0, bool showRealAuthor = false}) async => [];
  @override
  Future<List<RantModel>> getUserRants(String userId, {String? currentUserId, bool showRealAuthor = false}) async => [];
  @override
  Future<List<RantModel>> getSavedRants(String userId, {bool showRealAuthor = false}) async => [];
  @override
  Future<List<RantModel>> getPendingRants({int limit = 50, int offset = 0, bool showRealAuthor = true}) async => rants.values.where((r) => r.status == RantStatus.pending).toList();
  @override
  Future<void> createRant(RantModel rant, {Transaction? txn}) async => rants[rant.id] = rant;
  @override
  Future<void> updateRant(RantModel rant, {Transaction? txn}) async => rants[rant.id] = rant;
  @override
  Future<void> updateRantStatus(String rantId, RantStatus status, {String? removalReason, Transaction? txn}) async {
    final r = rants[rantId];
    if (r != null) {
      rants[rantId] = r.copyWith(status: status, removalReason: removalReason);
    }
  }
  @override
  Future<void> deleteRant(String rantId, {Transaction? txn}) async => rants.remove(rantId);
  @override
  Future<List<Map<String, dynamic>>> getCourtLeaderboard({int limit = 10}) async => [];
  @override
  Future<Map<String, int>> getRantCountsByMood() async => {'Salty': 5, 'Victory': 3};
  @override
  Future<Map<String, int>> getRantCountsByCategory() async => {'Line Disputes': 4, 'Kitchen Violations': 2};
  @override
  Future<Map<String, int>> getUserStats(String userId) async => {'totalRants': 0, 'approvedRants': 0, 'reactionsReceived': 0};
}

class FakeReportRepository implements ReportRepository {
  final Map<String, ReportModel> reports = {};

  @override
  Future<void> createReport(ReportModel report, {Transaction? txn}) async => reports[report.id] = report;
  @override
  Future<bool> hasUserReported(String reporterId, ReportTargetType targetType, String targetId) async => false;
  @override
  Future<List<ReportModel>> getReports({ReportStatus? status, int limit = 50, int offset = 0}) async => reports.values.toList();
  @override
  Future<List<Map<String, dynamic>>> getReportsGroupedByTarget({ReportStatus? status}) async => [];
  @override
  Future<List<ReportModel>> getReportsForTarget(ReportTargetType targetType, String targetId) async => reports.values.where((r) => r.targetId == targetId).toList();
  @override
  Future<void> updateReportStatus(String reportId, ReportStatus status, {Transaction? txn}) async {}
  @override
  Future<void> updateReportsStatusForTarget(ReportTargetType targetType, String targetId, ReportStatus status, {Transaction? txn}) async {
    for (final key in reports.keys.toList()) {
      if (reports[key]!.targetId == targetId) {
        reports[key] = reports[key]!.copyWith(status: status);
      }
    }
  }
  @override
  Future<List<Map<String, dynamic>>> getReportsPerDay({int days = 7}) async => [];
  @override
  Future<List<Map<String, dynamic>>> getTopReportedUsers({int limit = 5}) async => [];
  @override
  Future<int> getOpenReportCount() async => reports.values.where((r) => r.status == ReportStatus.open).length;
}

class FakeLogRepository implements ModerationLogRepository {
  final List<ModerationLogModel> logs = [];

  @override
  Future<void> logAction(ModerationLogModel log, {Transaction? txn}) async => logs.add(log);
  @override
  Future<List<ModerationLogModel>> getAllLogs({int limit = 50, int offset = 0}) async => logs;
  @override
  Future<List<ModerationLogModel>> getLogsForUser(String userId) async => logs.where((l) => l.targetUserId == userId).toList();
}

class FakeNotificationRepository implements NotificationRepository {
  final List<AppNotificationModel> notifs = [];

  @override
  Future<void> createNotification(AppNotificationModel notif, {Transaction? txn}) async => notifs.add(notif);
  @override
  Future<List<AppNotificationModel>> getUserNotifications(String userId, {int limit = 50, int offset = 0}) async => notifs.where((n) => n.userId == userId).toList();
  @override
  Future<int> getUnreadCount(String userId) async => notifs.where((n) => n.userId == userId && !n.isRead).length;
  @override
  Future<void> markAsRead(String id, {Transaction? txn}) async {}
  @override
  Future<void> markAllAsRead(String userId, {Transaction? txn}) async {}
  @override
  Future<void> deleteNotification(String id, {Transaction? txn}) async {}
}

void main() {
  group('ModerationService Tests', () {
    late FakeUserRepository userRepo;
    late FakeRantRepository rantRepo;
    late FakeReportRepository reportRepo;
    late FakeLogRepository logRepo;
    late FakeNotificationRepository notifRepo;
    late ModerationService modService;

    late UserModel moderator;
    late UserModel regularUser;

    setUp(() async {
      userRepo = FakeUserRepository();
      rantRepo = FakeRantRepository();
      reportRepo = FakeReportRepository();
      logRepo = FakeLogRepository();
      notifRepo = FakeNotificationRepository();

      modService = ModerationService(
        userRepository: userRepo,
        rantRepository: rantRepo,
        reportRepository: reportRepo,
        logRepository: logRepo,
        notificationService: NotificationService(notificationRepository: notifRepo),
      );

      moderator = UserModel(
        id: 'mod_1',
        username: 'court_mod',
        email: 'mod@court.com',
        passwordHash: 'hash',
        salt: 'salt',
        role: UserRole.moderator,
        createdAt: DateTime.now(),
      );
      await userRepo.createUser(moderator);

      regularUser = UserModel(
        id: 'user_1',
        username: 'salty_player',
        email: 'salty@court.com',
        passwordHash: 'hash',
        salt: 'salt',
        role: UserRole.user,
        strikes: 0,
        approvedRantCount: 1,
        createdAt: DateTime.now(),
      );
      await userRepo.createUser(regularUser);
    });

    test('Non-moderator cannot call moderation actions', () async {
      expect(
        () => modService.approveRant(
          moderator: regularUser, // regular user is not a mod
          rantId: 'any_id',
        ),
        throwsA(isA<UnauthorizedModerationException>()),
      );
    });

    test('approveRant marks approved, increments trust count, logs action, and notifies', () async {
      final rant = RantModel(
        id: 'rant_pending_01',
        authorId: regularUser.id,
        title: 'New Dink Discovery',
        body: 'Great pickleball dinking rally today on court 2.',
        moodTag: MoodTag.victory,
        category: RantCategory.goodVibes,
        intensity: 2,
        status: RantStatus.pending,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await rantRepo.createRant(rant);

      await modService.approveRant(moderator: moderator, rantId: rant.id);

      // Status updated to approved
      expect(rantRepo.rants[rant.id]?.status, equals(RantStatus.approved));

      // Author trust count incremented (from 1 to 2)
      expect(userRepo.users[regularUser.id]?.approvedRantCount, equals(2));

      // Action logged
      expect(logRepo.logs.any((l) => l.action == 'approve' && l.targetId == rant.id), isTrue);

      // Notification sent
      expect(notifRepo.notifs.any((n) => n.userId == regularUser.id && n.type == NotificationType.rantApproved), isTrue);
    });

    test('removeRant without strike updates status to removed and keeps strikes 0', () async {
      final rant = RantModel(
        id: 'rant_02',
        authorId: regularUser.id,
        title: 'Random pizza recommendation',
        body: 'Who likes deep dish pizza after tennis court workouts?',
        moodTag: MoodTag.question,
        category: RantCategory.goodVibes,
        intensity: 1,
        status: RantStatus.pending,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await rantRepo.createRant(rant);

      await modService.removeRant(
        moderator: moderator,
        rantId: rant.id,
        reason: 'Off-topic discussion',
        withStrike: false,
      );

      expect(rantRepo.rants[rant.id]?.status, equals(RantStatus.removed));
      expect(userRepo.users[regularUser.id]?.strikes, equals(0));
      expect(logRepo.logs.any((l) => l.action == 'remove'), isTrue);
    });

    test('removeRant with strike increments strikes', () async {
      final rant = RantModel(
        id: 'rant_03',
        authorId: regularUser.id,
        title: 'Hostile referee accusation',
        body: 'The referee is blind and stole our medal at the court tournament!',
        moodTag: MoodTag.salty,
        category: RantCategory.lineDisputes,
        intensity: 5,
        status: RantStatus.approved,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await rantRepo.createRant(rant);

      await modService.removeRant(
        moderator: moderator,
        rantId: rant.id,
        reason: 'Hostile conduct toward official',
        withStrike: true,
      );

      expect(rantRepo.rants[rant.id]?.status, equals(RantStatus.removed));
      expect(userRepo.users[regularUser.id]?.strikes, equals(1));
      expect(logRepo.logs.any((l) => l.action == 'strike'), isTrue);
      expect(notifRepo.notifs.any((n) => n.userId == regularUser.id && n.type == NotificationType.strike), isTrue);
    });

    test('3rd strike automatically suspends the user for 7 days and resets strikes', () async {
      // User already has 2 strikes
      final troubledUser = regularUser.copyWith(strikes: 2);
      await userRepo.createUser(troubledUser);

      final rant = RantModel(
        id: 'rant_strike_3',
        authorId: troubledUser.id,
        title: 'Offensive insult',
        body: 'Cheaters everywhere at the court!',
        moodTag: MoodTag.salty,
        category: RantCategory.badCalls,
        intensity: 5,
        status: RantStatus.approved,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await rantRepo.createRant(rant);

      await modService.removeRant(
        moderator: moderator,
        rantId: rant.id,
        reason: 'Severe profanity & hostility',
        withStrike: true,
      );

      final updatedUser = userRepo.users[troubledUser.id];
      expect(updatedUser, isNotNull);
      // Strikes reset to 0
      expect(updatedUser!.strikes, equals(0));
      // Status is suspended
      expect(updatedUser.status, equals(UserStatus.suspended));
      expect(updatedUser.isSuspended, isTrue);
      expect(updatedUser.suspendedUntil, isNotNull);
      // Suspension ends in roughly 7 days
      final diff = updatedUser.suspendedUntil!.difference(DateTime.now()).inDays;
      expect(diff, inInclusiveRange(6, 7));

      // Suspension logged
      expect(logRepo.logs.any((l) => l.action == 'suspend' && l.targetUserId == troubledUser.id), isTrue);

      // Suspension notification delivered
      expect(notifRepo.notifs.any((n) => n.userId == troubledUser.id && n.type == NotificationType.suspension), isTrue);
    });
  });
}
