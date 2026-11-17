import 'package:flutter_test/flutter_test.dart';
import 'package:picklerant/data/models/models.dart';
import 'package:picklerant/data/repositories/user_repository.dart';
import 'package:picklerant/providers/auth_provider.dart';
import 'package:picklerant/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeUserRepository implements UserRepository {
  final Map<String, UserModel> users = {};

  @override
  Future<UserModel?> getUserById(String id) async => users[id];

  @override
  Future<UserModel?> getUserByEmail(String email) async {
    return users.values.cast<UserModel?>().firstWhere(
          (u) => u?.email.toLowerCase() == email.toLowerCase(),
          orElse: () => null,
        );
  }

  @override
  Future<UserModel?> getUserByUsername(String username) async {
    return users.values.cast<UserModel?>().firstWhere(
          (u) => u?.username.toLowerCase() == username.toLowerCase(),
          orElse: () => null,
        );
  }

  @override
  Future<void> createUser(UserModel user) async {
    users[user.id] = user;
  }

  @override
  Future<void> updateUser(UserModel user) async {
    users[user.id] = user;
  }

  @override
  Future<List<UserModel>> getAllUsers({
    String? query,
    UserRole? role,
    UserStatus? status,
    int limit = 50,
    int offset = 0,
  }) async {
    return users.values.toList();
  }

  @override
  Future<void> updateStrikes(String userId, int strikes) async {
    final u = users[userId];
    if (u != null) {
      users[userId] = u.copyWith(strikes: strikes);
    }
  }

  @override
  Future<void> updateStatus(
    String userId,
    UserStatus status, {
    DateTime? suspendedUntil,
  }) async {
    final u = users[userId];
    if (u != null) {
      users[userId] = u.copyWith(
        status: status,
        suspendedUntil: suspendedUntil,
        clearSuspendedUntil: suspendedUntil == null,
      );
    }
  }

  @override
  Future<void> updateRole(String userId, UserRole role) async {
    final u = users[userId];
    if (u != null) {
      users[userId] = u.copyWith(role: role);
    }
  }

  @override
  Future<void> incrementApprovedRants(String userId) async {
    final u = users[userId];
    if (u != null) {
      users[userId] = u.copyWith(approvedRantCount: u.approvedRantCount + 1);
    }
  }

  @override
  Future<int> getUserCount() async => users.length;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeUserRepository fakeRepo;
  late AuthService authService;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    fakeRepo = FakeUserRepository();
    authService = AuthService(userRepository: fakeRepo);
  });

  group('AuthService Registration & Login Tests', () {
    test('register creates user profile with initial trust count 0', () async {
      final user = await authService.register(
        username: 'spin_doctor',
        email: 'spin@court.com',
        password: 'Password123!',
        skillLevel: SkillLevel.advanced,
      );

      expect(user.username, equals('spin_doctor'));
      expect(user.email, equals('spin@court.com'));
      expect(user.role, equals(UserRole.user));
      expect(user.approvedRantCount, equals(0)); // Trust rule starts at 0

      // Verify stored in repository
      final inDb = await fakeRepo.getUserById(user.id);
      expect(inDb, isNotNull);
      expect(inDb!.username, equals('spin_doctor'));
    });

    test('register rejects duplicate username and duplicate email', () async {
      await authService.register(
        username: 'pickle_fan',
        email: 'fan@court.com',
        password: 'Password123!',
      );

      // Duplicate username
      expect(
        () => authService.register(
          username: 'pickle_fan',
          email: 'another@court.com',
          password: 'Password123!',
        ),
        throwsA(isA<AuthException>()),
      );

      // Duplicate email
      expect(
        () => authService.register(
          username: 'different_user',
          email: 'fan@court.com',
          password: 'Password123!',
        ),
        throwsA(isA<AuthException>()),
      );
    });

    test('login succeeds with registered account', () async {
      await authService.register(
        username: 'court_king',
        email: 'king@pickle.com',
        password: 'SecretPassword123!',
      );

      final loggedInEmail = await authService.login(
        emailOrUsername: 'king@pickle.com',
        password: 'SecretPassword123!',
      );
      expect(loggedInEmail.username, equals('court_king'));

      expect(
        () => authService.login(
          emailOrUsername: 'unknown@pickle.com',
          password: 'SecretPassword123!',
        ),
        throwsA(isA<AuthException>()),
      );
    });

    test('login blocks banned users', () async {
      final user = await authService.register(
        username: 'cheater_joe',
        email: 'joe@court.com',
        password: 'Password123!',
      );

      // Ban user
      await fakeRepo.updateStatus(user.id, UserStatus.banned);

      expect(
        () => authService.login(
          emailOrUsername: 'joe@court.com',
          password: 'Password123!',
        ),
        throwsA(isA<AuthException>()),
      );
    });

    test('suspended user can log in, and expired suspension auto-clears', () async {
      final user = await authService.register(
        username: 'salty_steve',
        email: 'steve@court.com',
        password: 'Password123!',
      );

      // 1. Actively suspended until tomorrow
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      await fakeRepo.updateStatus(user.id, UserStatus.suspended, suspendedUntil: tomorrow);

      final loggedInActiveSuspension = await authService.login(
        emailOrUsername: 'steve@court.com',
        password: 'Password123!',
      );
      expect(loggedInActiveSuspension.status, equals(UserStatus.suspended));
      expect(loggedInActiveSuspension.isSuspended, isTrue);

      // 2. Expired suspension (yesterday)
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      await fakeRepo.updateStatus(user.id, UserStatus.suspended, suspendedUntil: yesterday);

      final loggedInExpired = await authService.login(
        emailOrUsername: 'steve@court.com',
        password: 'Password123!',
      );
      // Auto-clears to active!
      expect(loggedInExpired.status, equals(UserStatus.active));
      expect(loggedInExpired.isSuspended, isFalse);
    });
  });

  group('AuthProvider Role & Permission Tests', () {
    test('AuthProvider exposes correct role and posting permissions', () async {
      final provider = AuthProvider(authService: authService);

      // Register and login
      await provider.register(
        username: 'regular_player',
        email: 'reg@court.com',
        password: 'Password123!',
      );

      expect(provider.isAuthenticated, isTrue);
      expect(provider.isModerator, isFalse);
      expect(provider.isAdmin, isFalse);
      expect(provider.canPost, isTrue);
      expect(provider.meetsTrustThreshold, isFalse); // 0 approved rants

      // Promote to moderator
      final modUser = provider.currentUser!.copyWith(role: UserRole.moderator);
      provider.updateCurrentUser(modUser);
      expect(provider.isModerator, isTrue);
      expect(provider.isAdmin, isFalse);

      // Promote to admin
      final adminUser = provider.currentUser!.copyWith(role: UserRole.admin);
      provider.updateCurrentUser(adminUser);
      expect(provider.isModerator, isTrue);
      expect(provider.isAdmin, isTrue);

      // Suspend user
      final suspendedUser = provider.currentUser!.copyWith(
        status: UserStatus.suspended,
        suspendedUntil: DateTime.now().add(const Duration(days: 7)),
      );
      provider.updateCurrentUser(suspendedUser);
      expect(provider.isSuspended, isTrue);
      expect(provider.canPost, isFalse); // Suspended users CANNOT post!

      // Logout
      await provider.logout();
      expect(provider.isAuthenticated, isFalse);
      expect(provider.canPost, isFalse);
    });
  });
}
