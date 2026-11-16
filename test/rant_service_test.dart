import 'package:flutter_test/flutter_test.dart';
import 'package:picklerant/data/models/models.dart';
import 'package:picklerant/data/repositories/repositories.dart';
import 'package:picklerant/services/keyword_filter_service.dart';
import 'package:picklerant/services/notification_service.dart';
import 'package:picklerant/services/rant_service.dart';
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
  Future<void> updateStrikes(String userId, int strikes, {Transaction? txn}) async {}
  @override
  Future<void> updateStatus(String userId, UserStatus status, {DateTime? suspendedUntil, Transaction? txn}) async {}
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
  Future<List<RantModel>> getFeed({String? currentUserId, MoodTag? mood, RantCategory? category, RantSort sort = RantSort.newest, int limit = 10, int offset = 0, bool showRealAuthor = false}) async => rants.values.where((r) => r.status == RantStatus.approved).toList();
  @override
  Future<RantModel?> getRantOfTheWeek({String? currentUserId, bool showRealAuthor = false}) async => rants.values.firstOrNull;
  @override
  Future<List<RantModel>> searchRants({required String query, String? currentUserId, MoodTag? mood, RantCategory? category, String? courtName, SkillLevel? authorSkillLevel, int? minIntensity, int? maxIntensity, int limit = 20, int offset = 0, bool showRealAuthor = false}) async => [];
  @override
  Future<List<RantModel>> getUserRants(String userId, {String? currentUserId, bool showRealAuthor = false}) async => rants.values.where((r) => r.authorId == userId).toList();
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
  Future<Map<String, int>> getRantCountsByMood() async => {};
  @override
  Future<Map<String, int>> getRantCountsByCategory() async => {};
  @override
  Future<Map<String, int>> getUserStats(String userId) async => {'totalRants': 0, 'approvedRants': 0, 'reactionsReceived': 0};
}

class FakeReactionRepository implements ReactionRepository {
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

class FakeCommentRepository implements CommentRepository {
  final Map<String, CommentModel> comments = {};

  @override
  Future<List<CommentModel>> getCommentsByRantId(String rantId, {bool includeRemoved = false}) async => comments.values.where((c) => c.rantId == rantId).toList();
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

class FakeBookmarkRepository implements BookmarkRepository {
  final Set<String> bookmarks = {};

  @override
  Future<bool> isBookmarked(String userId, String rantId) async => bookmarks.contains('$userId:$rantId');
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
  @override
  Future<List<String>> getBookmarkedRantIds(String userId) async => [];
}

class FakeNotificationRepository implements NotificationRepository {
  final List<AppNotificationModel> notifications = [];

  @override
  Future<void> createNotification(AppNotificationModel notif, {Transaction? txn}) async => notifications.add(notif);
  @override
  Future<List<AppNotificationModel>> getUserNotifications(String userId, {int limit = 50, int offset = 0}) async => notifications.where((n) => n.userId == userId).toList();
  @override
  Future<int> getUnreadCount(String userId) async => notifications.where((n) => n.userId == userId && !n.isRead).length;
  @override
  Future<void> markAsRead(String id, {Transaction? txn}) async {}
  @override
  Future<void> markAllAsRead(String userId, {Transaction? txn}) async {}
  @override
  Future<void> deleteNotification(String id, {Transaction? txn}) async {}
}

void main() {
  group('KeywordFilterService Unit Tests', () {
    const filter = KeywordFilterService();

    test('detects pickleball keywords accurately (whole words, case-insensitive)', () {
      expect(filter.isLikelyPickleball('He stepped right into the kitchen!'), isTrue);
      expect(filter.isLikelyPickleball('Great DINK rally on court 3'), isTrue);
      expect(filter.isLikelyPickleball('What paddle are you using?'), isTrue);
      expect(filter.isLikelyPickleball('Did you see that Erne attempt?'), isTrue);
      expect(filter.isLikelyPickleball('Hit a baseline third shot drop.'), isTrue);
    });

    test('rejects off-topic text with no pickleball keywords', () {
      expect(filter.isLikelyPickleball('Anyone want to buy my used refrigerator?'), isFalse);
      expect(filter.isLikelyPickleball('Best burgers and fries in town tonight.'), isFalse);
      expect(filter.isLikelyPickleball('Check out this random crypto website.'), isFalse);
    });

    test('detects banned words accurately', () {
      expect(filter.containsBannedWords('You cheat on every point!'), isTrue);
      expect(filter.containsBannedWords('Clean sportsmanship only.'), isFalse);
    });

    test('analyze method flags off-topic and banned appropriately', () {
      final validAnalysis = filter.analyze('Bad call at the court', 'His serve bounced out.');
      expect(validAnalysis.isLikelyPickleball, isTrue);
      expect(validAnalysis.hasBannedWords, isFalse);
      expect(validAnalysis.shouldFlagPending, isFalse);

      final offTopicAnalysis = filter.analyze('Weather today', 'It was raining in the morning.');
      expect(offTopicAnalysis.isLikelyPickleball, isFalse);
      expect(offTopicAnalysis.shouldFlagPending, isTrue);
    });
  });

  group('RantService Business Rules & Trust Rules Tests', () {
    late FakeUserRepository userRepo;
    late FakeRantRepository rantRepo;
    late FakeReactionRepository rxRepo;
    late FakeCommentRepository cmtRepo;
    late FakeBookmarkRepository bmRepo;
    late FakeNotificationRepository notifRepo;
    late RantService rantService;

    setUp(() {
      userRepo = FakeUserRepository();
      rantRepo = FakeRantRepository();
      rxRepo = FakeReactionRepository();
      cmtRepo = FakeCommentRepository();
      bmRepo = FakeBookmarkRepository();
      notifRepo = FakeNotificationRepository();

      rantService = RantService(
        rantRepository: rantRepo,
        userRepository: userRepo,
        reactionRepository: rxRepo,
        commentRepository: cmtRepo,
        bookmarkRepository: bmRepo,
        notificationService: NotificationService(notificationRepository: notifRepo),
      );
    });

    test('New user (< 3 approved rants) has rants set to PENDING', () async {
      final newUser = UserModel(
        id: 'u_new',
        username: 'rookie_dinker',
        email: 'rookie@court.com',
        passwordHash: 'hash',
        salt: 'salt',
        approvedRantCount: 1, // < 3 approved rants
        createdAt: DateTime.now(),
      );
      await userRepo.createUser(newUser);

      final result = await rantService.createRant(
        author: newUser,
        title: 'My first pickleball game',
        body: 'Learned how to dink in the kitchen today!',
        moodTag: MoodTag.victory,
        category: RantCategory.goodVibes,
        intensity: 2,
      );

      expect(result.isLive, isFalse);
      expect(result.rant.status, equals(RantStatus.pending));
      expect(rantRepo.rants[result.rant.id]?.status, equals(RantStatus.pending));
    });

    test('Rant without pickleball keywords is flagged off-topic and forced to PENDING', () async {
      final trustedUser = UserModel(
        id: 'u_trusted',
        username: 'veteran_player',
        email: 'vet@court.com',
        passwordHash: 'hash',
        salt: 'salt',
        approvedRantCount: 5, // >= 3 approved rants
        createdAt: DateTime.now(),
      );
      await userRepo.createUser(trustedUser);

      final result = await rantService.createRant(
        author: trustedUser,
        title: 'Where can I buy pizza?',
        body: 'Looking for a good slice of pepperoni and garlic bread tonight.',
        moodTag: MoodTag.question,
        category: RantCategory.goodVibes,
        intensity: 1,
      );

      expect(result.isLive, isFalse);
      expect(result.rant.flaggedOffTopic, isTrue);
      expect(result.rant.status, equals(RantStatus.pending));
    });

    test('Trusted user (>= 3 approved rants) with on-topic keywords is instantly APPROVED', () async {
      final trustedUser = UserModel(
        id: 'u_trusted',
        username: 'veteran_player',
        email: 'vet@court.com',
        passwordHash: 'hash',
        salt: 'salt',
        approvedRantCount: 5, // >= 3 approved rants
        createdAt: DateTime.now(),
      );
      await userRepo.createUser(trustedUser);

      final result = await rantService.createRant(
        author: trustedUser,
        title: 'Line dispute at the baseline',
        body: 'My opponent called my deep serve out when it hit the line!',
        moodTag: MoodTag.salty,
        category: RantCategory.lineDisputes,
        intensity: 4,
      );

      expect(result.isLive, isTrue);
      expect(result.rant.status, equals(RantStatus.approved));
      expect(result.rant.flaggedOffTopic, isFalse);
      expect(userRepo.users[trustedUser.id]?.approvedRantCount, equals(6));
    });

    test('Suspended user CANNOT post, comment, or react', () async {
      final suspendedUser = UserModel(
        id: 'u_suspended',
        username: 'suspended_sam',
        email: 'sam@court.com',
        passwordHash: 'hash',
        salt: 'salt',
        status: UserStatus.suspended,
        suspendedUntil: DateTime.now().add(const Duration(days: 5)),
        createdAt: DateTime.now(),
      );
      await userRepo.createUser(suspendedUser);

      // Cannot create rant
      expect(
        () => rantService.createRant(
          author: suspendedUser,
          title: 'Heated pickleball paddle argument',
          body: 'We argued over the kitchen line.',
          moodTag: MoodTag.drama,
          category: RantCategory.paddleDrama,
          intensity: 3,
        ),
        throwsA(isA<SuspendedUserException>()),
      );

      // Cannot react
      expect(
        () => rantService.toggleReaction(
          rantId: 'some_rant',
          currentUser: suspendedUser,
          type: ReactionType.picklePower,
        ),
        throwsA(isA<SuspendedUserException>()),
      );

      // Cannot comment
      expect(
        () => rantService.addComment(
          rantId: 'some_rant',
          currentUser: suspendedUser,
          body: 'Testing comment',
        ),
        throwsA(isA<SuspendedUserException>()),
      );
    });

    test('Reaction toggle works (add, switch, remove)', () async {
      final user = UserModel(
        id: 'u_reactor',
        username: 'reactor_dan',
        email: 'dan@court.com',
        passwordHash: 'hash',
        salt: 'salt',
        createdAt: DateTime.now(),
      );
      const rantId = 'rant_123';

      // 1. Add reaction
      final r1 = await rantService.toggleReaction(
        rantId: rantId,
        currentUser: user,
        type: ReactionType.picklePower,
      );
      expect(r1, equals(ReactionType.picklePower));

      // 2. Switch reaction to haha
      final r2 = await rantService.toggleReaction(
        rantId: rantId,
        currentUser: user,
        type: ReactionType.haha,
      );
      expect(r2, equals(ReactionType.haha));

      // 3. Tap same reaction removes it
      final r3 = await rantService.toggleReaction(
        rantId: rantId,
        currentUser: user,
        type: ReactionType.haha,
      );
      expect(r3, isNull);
    });
  });
}
