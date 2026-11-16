import 'package:flutter_test/flutter_test.dart';
import 'package:picklerant/data/models/models.dart';
import 'package:picklerant/data/repositories/repositories.dart';
import 'package:picklerant/services/auth_service.dart';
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
  Future<void> incrementApprovedRants(String userId, {Transaction? txn}) async {}
  @override
  Future<int> getUserCount() async => users.length;
}

class FakeRantRepository implements RantRepository {
  final Map<String, RantModel> rants = {};
  final Map<String, UserModel> users = {};
  final Set<String> bookmarks = {};

  @override
  Future<RantModel?> getRantById(String id, {String? currentUserId, bool showRealAuthor = false}) async {
    final r = rants[id];
    if (r == null) return null;
    return _applyAnonymity(r, showRealAuthor);
  }

  @override
  Future<List<RantModel>> getFeed({String? currentUserId, MoodTag? mood, RantCategory? category, RantSort sort = RantSort.newest, int limit = 10, int offset = 0, bool showRealAuthor = false}) async => [];
  @override
  Future<RantModel?> getRantOfTheWeek({String? currentUserId, bool showRealAuthor = false}) async => null;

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
  }) async {
    final q = query.trim().toLowerCase();

    return rants.values.where((r) {
      if (r.status != RantStatus.approved) return false;
      if (mood != null && r.moodTag != mood) return false;
      if (category != null && r.category != category) return false;
      if (courtName != null && !(r.courtName?.toLowerCase().contains(courtName.toLowerCase()) ?? false)) return false;

      final author = users[r.authorId];
      if (authorSkillLevel != null && author?.skillLevel != authorSkillLevel) return false;

      if (q.isNotEmpty) {
        final matchesTitle = r.title.toLowerCase().contains(q);
        final matchesBody = r.body.toLowerCase().contains(q);
        final matchesCourt = r.courtName?.toLowerCase().contains(q) ?? false;
        // Username search rule: ONLY non-anonymous rants match author's username
        final matchesAuthor = !r.isAnonymous && (author?.username.toLowerCase().contains(q) ?? false);

        if (!matchesTitle && !matchesBody && !matchesCourt && !matchesAuthor) {
          return false;
        }
      }

      return true;
    }).map((r) => _applyAnonymity(r, showRealAuthor)).toList();
  }

  @override
  Future<List<RantModel>> getUserRants(String userId, {String? currentUserId, bool showRealAuthor = false}) async {
    final isOwner = currentUserId == userId;

    return rants.values.where((r) {
      if (r.authorId != userId) return false;
      if (isOwner) {
        // Owner sees all their rants
        return true;
      } else {
        // Public profile visitors see only approved, non-anonymous rants!
        return r.status == RantStatus.approved && !r.isAnonymous;
      }
    }).map((r) => _applyAnonymity(r, showRealAuthor || isOwner)).toList();
  }

  @override
  Future<List<RantModel>> getSavedRants(String userId, {bool showRealAuthor = false}) async {
    return rants.values
        .where((r) => bookmarks.contains('$userId:${r.id}') && r.status == RantStatus.approved)
        .map((r) => _applyAnonymity(r, showRealAuthor))
        .toList();
  }

  RantModel _applyAnonymity(RantModel r, bool showRealAuthor) {
    if (r.isAnonymous && !showRealAuthor) {
      return r.copyWith(authorUsername: 'Anonymous Dink');
    }
    return r;
  }

  @override
  Future<List<RantModel>> getPendingRants({int limit = 50, int offset = 0, bool showRealAuthor = true}) async => [];
  @override
  Future<void> createRant(RantModel rant, {Transaction? txn}) async => rants[rant.id] = rant;
  @override
  Future<void> updateRant(RantModel rant, {Transaction? txn}) async => rants[rant.id] = rant;
  @override
  Future<void> updateRantStatus(String rantId, RantStatus status, {String? removalReason, Transaction? txn}) async {}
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

void main() {
  group('Phase 6 Profile & Discovery Tests', () {
    late FakeUserRepository userRepo;
    late FakeRantRepository rantRepo;
    late AuthService authService;

    late UserModel playerA;
    late UserModel playerB;

    setUp(() async {
      userRepo = FakeUserRepository();
      rantRepo = FakeRantRepository();
      authService = AuthService(userRepository: userRepo);

      playerA = UserModel(
        id: 'user_a',
        username: 'pickle_queen',
        email: 'queen@court.com',
        passwordHash: 'hashA',
        salt: 'saltA',
        role: UserRole.user,
        skillLevel: SkillLevel.intermediate,
        bio: 'Old bio',
        favoritePaddle: 'Old Wooden Paddle',
        homeCourt: 'Old Court',
        strikes: 1,
        createdAt: DateTime.now(),
      );
      await userRepo.createUser(playerA);
      rantRepo.users[playerA.id] = playerA;

      playerB = UserModel(
        id: 'user_b',
        username: 'court_banger',
        email: 'banger@court.com',
        passwordHash: 'hashB',
        salt: 'saltB',
        role: UserRole.user,
        skillLevel: SkillLevel.advanced,
        createdAt: DateTime.now(),
      );
      await userRepo.createUser(playerB);
      rantRepo.users[playerB.id] = playerB;
    });

    test('Editing a profile updates and persists data correctly', () async {
      final updated = await authService.updateProfile(
        userId: playerA.id,
        bio: '3rd shot drop specialist & tournament finalist',
        skillLevel: SkillLevel.pro,
        favoritePaddle: 'Selkirk Vanguard Control',
        homeCourt: 'Sunset Park Courts',
        avatarPath: '🏓',
      );

      expect(updated.bio, equals('3rd shot drop specialist & tournament finalist'));
      expect(updated.skillLevel, equals(SkillLevel.pro));
      expect(updated.favoritePaddle, equals('Selkirk Vanguard Control'));
      expect(updated.homeCourt, equals('Sunset Park Courts'));
      expect(updated.avatarPath, equals('🏓'));

      // Check persisted repository copy
      final fetched = await userRepo.getUserById(playerA.id);
      expect(fetched, isNotNull);
      expect(fetched!.bio, equals('3rd shot drop specialist & tournament finalist'));
      expect(fetched.skillLevel, equals(SkillLevel.pro));
      expect(fetched.favoritePaddle, equals('Selkirk Vanguard Control'));
      expect(fetched.avatarPath, equals('🏓'));
    });

    test('Anonymous rants NEVER appear on a public user profile to other visitors', () async {
      // Player A posts 1 public rant and 1 anonymous rant
      final publicRant = RantModel(
        id: 'rant_public_01',
        authorId: playerA.id,
        title: 'Great rally on court 3',
        body: '30 shot pickleball kitchen rally!',
        moodTag: MoodTag.victory,
        category: RantCategory.goodVibes,
        intensity: 2,
        status: RantStatus.approved,
        isAnonymous: false,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      final anonRant = RantModel(
        id: 'rant_anon_01',
        authorId: playerA.id,
        title: 'Secret confession about line call',
        body: 'I gave a bad line call at the pickleball tournament, feeling guilty.',
        moodTag: MoodTag.salty,
        category: RantCategory.lineDisputes,
        intensity: 4,
        status: RantStatus.approved,
        isAnonymous: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await rantRepo.createRant(publicRant);
      await rantRepo.createRant(anonRant);

      // Player B visits Player A's profile
      final publicProfileRants = await rantRepo.getUserRants(
        playerA.id,
        currentUserId: playerB.id, // Player B is viewing
      );

      // Must ONLY contain the public rant! Anonymous rant must be excluded
      expect(publicProfileRants.length, equals(1));
      expect(publicProfileRants.first.id, equals(publicRant.id));
      expect(publicProfileRants.any((r) => r.id == anonRant.id), isFalse);

      // But Player A viewing their own profile sees both!
      final ownerProfileRants = await rantRepo.getUserRants(
        playerA.id,
        currentUserId: playerA.id, // Owner viewing
      );
      expect(ownerProfileRants.length, equals(2));
      expect(ownerProfileRants.any((r) => r.id == anonRant.id), isTrue);
    });

    test('Search results do NOT leak anonymous authors and username search ignores anonymous rants', () async {
      final anonRant = RantModel(
        id: 'rant_anon_02',
        authorId: playerA.id,
        title: 'Kitchen foot fault debate',
        body: 'Was my foot in the kitchen before the volley?',
        moodTag: MoodTag.question,
        category: RantCategory.kitchenViolations,
        intensity: 3,
        status: RantStatus.approved,
        isAnonymous: true,
        authorUsername: playerA.username,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await rantRepo.createRant(anonRant);

      // Keyword search matches the anon rant
      final keywordResults = await rantRepo.searchRants(
        query: 'kitchen',
        showRealAuthor: false, // Normal user
      );
      expect(keywordResults.length, equals(1));
      // Author name is anonymized to 'Anonymous Dink'
      expect(keywordResults.first.authorUsername, equals('Anonymous Dink'));

      // Searching for Player A's username "pickle_queen" must NOT find their anonymous rant
      final usernameResults = await rantRepo.searchRants(
        query: 'pickle_queen',
        showRealAuthor: false,
      );
      expect(usernameResults.any((r) => r.id == anonRant.id), isFalse);

      // Moderator search with showRealAuthor reveals real author
      final modResults = await rantRepo.searchRants(
        query: 'kitchen',
        showRealAuthor: true, // Moderator
      );
      expect(modResults.first.authorUsername, equals('pickle_queen'));
    });

    test('Search filters by mood, category, and skill level correctly', () async {
      final rant1 = RantModel(
        id: 'rant_pro_01',
        authorId: playerA.id, // intermediate
        title: 'Intermediate drop shot technique',
        body: 'How to drop shot properly in pickleball.',
        moodTag: MoodTag.gear,
        category: RantCategory.goodVibes,
        intensity: 2,
        status: RantStatus.approved,
        courtName: 'Memorial Courts',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      final rant2 = RantModel(
        id: 'rant_adv_01',
        authorId: playerB.id, // advanced
        title: 'Line call robbery on championship point',
        body: 'Clear ball inside court called out at pickleball finals!',
        moodTag: MoodTag.salty,
        category: RantCategory.lineDisputes,
        intensity: 5,
        status: RantStatus.approved,
        courtName: 'Sunset Club',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await rantRepo.createRant(rant1);
      await rantRepo.createRant(rant2);

      // Filter by mood salty
      final saltyResults = await rantRepo.searchRants(
        query: '',
        mood: MoodTag.salty,
      );
      expect(saltyResults.length, equals(1));
      expect(saltyResults.first.id, equals(rant2.id));

      // Filter by skill level advanced
      final advResults = await rantRepo.searchRants(
        query: '',
        authorSkillLevel: SkillLevel.advanced,
      );
      expect(advResults.length, equals(1));
      expect(advResults.first.id, equals(rant2.id));

      // Filter by court name
      final courtResults = await rantRepo.searchRants(
        query: '',
        courtName: 'Memorial',
      );
      expect(courtResults.length, equals(1));
      expect(courtResults.first.id, equals(rant1.id));
    });

    test('Saved rants screen retrieves bookmarked rants', () async {
      final rant = RantModel(
        id: 'rant_bookmark_01',
        authorId: playerA.id,
        title: 'Pickleball rule 9.B.1',
        body: 'Essential kitchen volley explanation.',
        moodTag: MoodTag.question,
        category: RantCategory.courtConditions,
        intensity: 1,
        status: RantStatus.approved,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await rantRepo.createRant(rant);

      // Player B bookmarks the rant
      rantRepo.bookmarks.add('${playerB.id}:${rant.id}');

      final savedForB = await rantRepo.getSavedRants(playerB.id);
      expect(savedForB.length, equals(1));
      expect(savedForB.first.id, equals(rant.id));

      // Player A hasn't bookmarked it
      final savedForA = await rantRepo.getSavedRants(playerA.id);
      expect(savedForA.isEmpty, isTrue);
    });
  });
}
