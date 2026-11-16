import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:picklerant/core/utils/password_hasher.dart';
import 'package:picklerant/data/models/models.dart';
import 'package:picklerant/data/repositories/repositories.dart';
import 'package:picklerant/services/auth_service.dart';
import 'package:picklerant/services/keyword_filter_service.dart';
import 'package:picklerant/services/moderation_service.dart';
import 'package:picklerant/services/notification_service.dart';
import 'package:picklerant/services/rant_service.dart';
import 'package:sqflite/sqflite.dart';

// In-Memory Repositories for End-to-End Workflow Testing

class InMemoryUserRepository implements UserRepository {
  final Map<String, UserModel> users = {};

  @override
  Future<UserModel?> getUserById(String id) async => users[id];
  @override
  Future<UserModel?> getUserByEmail(String email) async {
    for (final u in users.values) {
      if (u.email.toLowerCase() == email.toLowerCase()) return u;
    }
    return null;
  }
  @override
  Future<UserModel?> getUserByUsername(String username) async {
    for (final u in users.values) {
      if (u.username.toLowerCase() == username.toLowerCase()) return u;
    }
    return null;
  }
  @override
  Future<void> createUser(UserModel user, {Transaction? txn}) async => users[user.id] = user;
  @override
  Future<void> updateUser(UserModel user, {Transaction? txn}) async => users[user.id] = user;
  @override
  Future<List<UserModel>> getAllUsers({String? query, UserRole? role, UserStatus? status, int limit = 50, int offset = 0}) async => users.values.toList();
  @override
  Future<void> updateStrikes(String userId, int strikes, {Transaction? txn}) async {
    final u = users[userId];
    if (u != null) users[userId] = u.copyWith(strikes: strikes);
  }
  @override
  Future<void> updateStatus(String userId, UserStatus status, {DateTime? suspendedUntil, Transaction? txn}) async {
    final u = users[userId];
    if (u != null) users[userId] = u.copyWith(status: status, suspendedUntil: suspendedUntil);
  }
  @override
  Future<void> updateRole(String userId, UserRole role, {Transaction? txn}) async {
    final u = users[userId];
    if (u != null) users[userId] = u.copyWith(role: role);
  }
  @override
  Future<void> incrementApprovedRants(String userId, {Transaction? txn}) async {
    final u = users[userId];
    if (u != null) users[userId] = u.copyWith(approvedRantCount: u.approvedRantCount + 1);
  }
  @override
  Future<int> getUserCount() async => users.length;
}

class InMemoryRantRepository implements RantRepository {
  final Map<String, RantModel> rants = {};

  @override
  Future<RantModel?> getRantById(String id, {String? currentUserId, bool showRealAuthor = false}) async => rants[id];

  @override
  Future<List<RantModel>> getFeed({
    String? currentUserId,
    MoodTag? mood,
    RantCategory? category,
    RantSort sort = RantSort.newest,
    int limit = 10,
    int offset = 0,
    bool showRealAuthor = false,
  }) async {
    // Only approved rants appear in public feed
    return rants.values.where((r) => r.status == RantStatus.approved).toList();
  }

  @override
  Future<RantModel?> getRantOfTheWeek({String? currentUserId, bool showRealAuthor = false}) async => rants.values.firstOrNull;

  @override
  Future<List<RantModel>> searchRants({
    required String query,
    String? currentUserId,
    MoodTag? mood,
    RantCategory? category,
    String? courtName,
    SkillLevel? authorSkillLevel,
    int? minIntensity,
    int? maxIntensity,
    int limit = 20,
    int offset = 0,
    bool showRealAuthor = false,
  }) async => rants.values.where((r) => r.status == RantStatus.approved).toList();

  @override
  Future<List<RantModel>> getUserRants(String userId, {String? currentUserId, bool showRealAuthor = false}) async {
    final isOwner = currentUserId == userId;
    return rants.values.where((r) {
      if (r.authorId != userId) return false;
      return isOwner ? true : (r.status == RantStatus.approved && !r.isAnonymous);
    }).toList();
  }

  @override
  Future<List<RantModel>> getSavedRants(String userId, {bool showRealAuthor = false}) async => [];

  @override
  Future<List<RantModel>> getPendingRants({int limit = 50, int offset = 0, bool showRealAuthor = true}) async {
    return rants.values.where((r) => r.status == RantStatus.pending).toList();
  }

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
  Future<Map<String, int>> getRantCountsByMood() async => {};

  @override
  Future<Map<String, int>> getRantCountsByCategory() async => {};

  @override
  Future<Map<String, int>> getUserStats(String userId) async {
    final userRants = rants.values.where((r) => r.authorId == userId).toList();
    return {
      'totalRants': userRants.length,
      'approvedRants': userRants.where((r) => r.status == RantStatus.approved).length,
      'reactionsReceived': 0,
    };
  }
}

class InMemoryReactionRepository implements ReactionRepository {
  final Map<String, ReactionModel> reactions = {};

  @override
  Future<ReactionModel?> getReaction(String rantId, String userId) async => reactions['$rantId:$userId'];

  @override
  Future<ReactionType?> toggleReaction(String rantId, String userId, ReactionType type, {Transaction? txn}) async {
    final key = '$rantId:$userId';
    if (reactions.containsKey(key)) {
      if (reactions[key]!.type == type) {
        reactions.remove(key);
        return null;
      } else {
        reactions[key] = reactions[key]!.copyWith(type: type);
        return type;
      }
    } else {
      reactions[key] = ReactionModel(id: key, rantId: rantId, userId: userId, type: type, createdAt: DateTime.now());
      return type;
    }
  }

  @override
  Future<void> removeReaction(String rantId, String userId, {Transaction? txn}) async => reactions.remove('$rantId:$userId');

  @override
  Future<Map<ReactionType, int>> getReactionCounts(String rantId) async => {};
}

class InMemoryCommentRepository implements CommentRepository {
  final Map<String, CommentModel> comments = {};

  @override
  Future<List<CommentModel>> getCommentsByRantId(String rantId, {bool includeRemoved = false}) async {
    return comments.values.where((c) => c.rantId == rantId).toList();
  }

  @override
  Future<CommentModel?> getCommentById(String id) async => comments[id];

  @override
  Future<void> createComment(CommentModel comment, {Transaction? txn}) async => comments[comment.id] = comment;

  @override
  Future<void> updateCommentStatus(String commentId, CommentStatus status, {Transaction? txn}) async {}

  @override
  Future<void> deleteComment(String commentId, {Transaction? txn}) async => comments.remove(commentId);

  @override
  Future<int> getCommentCountForRant(String rantId) async => comments.values.where((c) => c.rantId == rantId).length;

  @override
  Future<List<CommentModel>> getUserComments(String userId, {int limit = 20}) async => comments.values.where((c) => c.authorId == userId).toList();
}

class InMemoryBookmarkRepository implements BookmarkRepository {
  final Set<String> bookmarks = {};

  @override
  Future<bool> isBookmarked(String userId, String rantId) async => bookmarks.contains('$userId:$rantId');

  @override
  Future<List<String>> getBookmarkedRantIds(String userId) async =>
      bookmarks.where((b) => b.startsWith('$userId:')).map((b) => b.split(':')[1]).toList();

  @override
  Future<bool> toggleBookmark(String userId, String rantId, {Transaction? txn}) async {
    final key = '$userId:$rantId';
    if (bookmarks.contains(key)) {
      bookmarks.remove(key);
      return false;
    } else {
      bookmarks.add(key);
      return true;
    }
  }
}

class InMemoryReportRepository implements ReportRepository {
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
  Future<List<ReportModel>> getReportsForTarget(ReportTargetType targetType, String targetId) async => [];
  @override
  Future<void> updateReportStatus(String reportId, ReportStatus status, {Transaction? txn}) async {}
  @override
  Future<void> updateReportsStatusForTarget(ReportTargetType targetType, String targetId, ReportStatus status, {Transaction? txn}) async {}
  @override
  Future<List<Map<String, dynamic>>> getReportsPerDay({int days = 7}) async => [];
  @override
  Future<List<Map<String, dynamic>>> getTopReportedUsers({int limit = 5}) async => [];
  @override
  Future<int> getOpenReportCount() async => 0;
}

class InMemoryLogRepository implements ModerationLogRepository {
  final List<ModerationLogModel> logs = [];

  @override
  Future<void> logAction(ModerationLogModel log, {Transaction? txn}) async => logs.add(log);
  @override
  Future<List<ModerationLogModel>> getAllLogs({int limit = 50, int offset = 0}) async => logs;
  @override
  Future<List<ModerationLogModel>> getLogsForUser(String userId) async => logs.where((l) => l.targetUserId == userId).toList();
}

class InMemoryNotificationRepository implements NotificationRepository {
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
  TestWidgetsFlutterBinding.ensureInitialized();

  group('End-to-End Integration Workflow: Signup -> Post Rant -> Moderator Approves -> Rant Appears in Feed', () {
    late InMemoryUserRepository userRepo;
    late InMemoryRantRepository rantRepo;
    late InMemoryReactionRepository reactionRepo;
    late InMemoryCommentRepository commentRepo;
    late InMemoryBookmarkRepository bookmarkRepo;
    late InMemoryReportRepository reportRepo;
    late InMemoryLogRepository logRepo;
    late InMemoryNotificationRepository notifRepo;

    late KeywordFilterService keywordFilter;
    late NotificationService notifService;
    late RantService rantService;
    late ModerationService modService;
    late AuthService authService;

    late UserModel courtModerator;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      userRepo = InMemoryUserRepository();
      rantRepo = InMemoryRantRepository();
      reactionRepo = InMemoryReactionRepository();
      commentRepo = InMemoryCommentRepository();
      bookmarkRepo = InMemoryBookmarkRepository();
      reportRepo = InMemoryReportRepository();
      logRepo = InMemoryLogRepository();
      notifRepo = InMemoryNotificationRepository();

      keywordFilter = KeywordFilterService();
      notifService = NotificationService(notificationRepository: notifRepo);

      rantService = RantService(
        rantRepository: rantRepo,
        userRepository: userRepo,
        reactionRepository: reactionRepo,
        commentRepository: commentRepo,
        bookmarkRepository: bookmarkRepo,
        keywordFilterService: keywordFilter,
        notificationService: notifService,
      );

      modService = ModerationService(
        userRepository: userRepo,
        rantRepository: rantRepo,
        commentRepository: commentRepo,
        reportRepository: reportRepo,
        logRepository: logRepo,
        notificationService: notifService,
      );

      authService = AuthService(userRepository: userRepo);

      // Seed moderator
      courtModerator = UserModel(
        id: 'mod_dink_master',
        username: 'head_moderator',
        email: 'mod@picklerant.com',
        passwordHash: PasswordHasher.hashPassword('ModPass123!', 'salt_mod'),
        salt: 'salt_mod',
        role: UserRole.moderator,
        createdAt: DateTime.now(),
      );
      await userRepo.createUser(courtModerator);
    });

    test('Full End-to-End Workflow: New User Signs Up, Submits Rant, Held for Review, Mod Approves, Appears in Feed', () async {
      // ----------------------------------------------------
      // STEP 1: User signs up
      // ----------------------------------------------------
      final newPlayer = await authService.register(
        username: 'kitchen_king',
        email: 'king@court.com',
        password: 'Password123!',
        skillLevel: SkillLevel.intermediate,
        favoritePaddle: 'CRBN 1X 16mm',
        homeCourt: 'Pecan Grove Center',
      );

      expect(newPlayer.id, isNotEmpty);
      expect(newPlayer.username, equals('kitchen_king'));
      expect(newPlayer.approvedRantCount, equals(0)); // New user starts with 0 approved rants
      expect(newPlayer.meetsTrustThreshold, isFalse);

      // ----------------------------------------------------
      // STEP 2: New user posts a rant
      // ----------------------------------------------------
      final result = await rantService.createRant(
        author: newPlayer,
        title: 'Controversial Kitchen Foot Fault on Championship Point',
        body: 'During our doubles tournament pickleball match, opponent clearly stepped in the kitchen before volleying the ball! Referee called it legal.',
        moodTag: MoodTag.salty,
        category: RantCategory.kitchenViolations,
        intensity: 4,
        courtName: 'Pecan Grove Center',
      );

      final postedRant = result.rant;
      expect(postedRant.status, equals(RantStatus.pending)); // Because trust rule: < 3 approved rants
      expect(result.isLive, isFalse);

      // Check author received submission notice
      expect(notifRepo.notifs.any((n) => n.userId == newPlayer.id), isTrue);

      // ----------------------------------------------------
      // STEP 3: Verify rant does NOT appear in public feed
      // ----------------------------------------------------
      final initialFeed = await rantService.getFeed();
      expect(initialFeed.any((r) => r.id == postedRant.id), isFalse);

      // ----------------------------------------------------
      // STEP 4: Moderator checks Pending Queue
      // ----------------------------------------------------
      final pendingQueue = await modService.getPendingQueue(courtModerator);
      expect(pendingQueue.any((r) => r.id == postedRant.id), isTrue);

      // ----------------------------------------------------
      // STEP 5: Moderator approves the rant
      // ----------------------------------------------------
      await modService.approveRant(
        moderator: courtModerator,
        rantId: postedRant.id,
      );

      // Verify DB status updated to approved
      final approvedRant = await rantRepo.getRantById(postedRant.id);
      expect(approvedRant!.status, equals(RantStatus.approved));

      // Verify author's approved_rant_count incremented
      final updatedPlayer = await userRepo.getUserById(newPlayer.id);
      expect(updatedPlayer!.approvedRantCount, equals(1));

      // Verify moderation log created
      expect(logRepo.logs.any((l) => l.action == 'approve' && l.targetId == postedRant.id), isTrue);

      // Verify approval notification delivered to author
      expect(notifRepo.notifs.any((n) => n.userId == newPlayer.id && n.type == NotificationType.rantApproved), isTrue);

      // ----------------------------------------------------
      // STEP 6: Rant now appears in public feed!
      // ----------------------------------------------------
      final liveFeed = await rantService.getFeed();
      expect(liveFeed.any((r) => r.id == postedRant.id), isTrue);
      expect(liveFeed.firstWhere((r) => r.id == postedRant.id).title, contains('Controversial Kitchen Foot Fault'));

      // ----------------------------------------------------
      // STEP 7: Another player reacts and comments on the rant
      // ----------------------------------------------------
      final otherPlayer = UserModel(
        id: 'fan_01',
        username: 'dink_fanatic',
        email: 'fan@court.com',
        passwordHash: 'hash',
        salt: 'salt',
        role: UserRole.user,
        createdAt: DateTime.now(),
      );
      await userRepo.createUser(otherPlayer);

      // React to the rant
      await rantService.toggleReaction(
        rantId: postedRant.id,
        currentUser: otherPlayer,
        type: ReactionType.picklePower,
      );

      // Post comment
      final comment = await rantService.addComment(
        rantId: postedRant.id,
        currentUser: otherPlayer,
        body: '100% agreed! The kitchen line never lies.',
      );
      expect(comment.id, isNotEmpty);

      // Author receives reaction and comment notifications
      final authorNotifs = await notifService.getUserNotifications(newPlayer.id);
      expect(authorNotifs.any((n) => n.type == NotificationType.reaction), isTrue);
      expect(authorNotifs.any((n) => n.type == NotificationType.comment), isTrue);
    });
  });
}
