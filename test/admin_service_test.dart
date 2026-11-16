import 'package:flutter_test/flutter_test.dart';
import 'package:picklerant/data/models/models.dart';
import 'package:picklerant/data/repositories/repositories.dart';
import 'package:picklerant/services/admin_service.dart';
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
  Future<List<UserModel>> getAllUsers({String? query, UserRole? role, UserStatus? status, int limit = 50, int offset = 0}) async {
    return users.values.where((u) {
      if (role != null && u.role != role) return false;
      if (status != null && u.status != status) return false;
      if (query != null && query.isNotEmpty) {
        final q = query.toLowerCase();
        if (!u.username.toLowerCase().contains(q) && !u.email.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  @override
  Future<void> updateStrikes(String userId, int strikes, {Transaction? txn}) async {
    final u = users[userId];
    if (u != null) users[userId] = u.copyWith(strikes: strikes);
  }

  @override
  Future<void> updateStatus(String userId, UserStatus status, {DateTime? suspendedUntil, Transaction? txn}) async {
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
  Future<void> updateRole(String userId, UserRole role, {Transaction? txn}) async {
    final u = users[userId];
    if (u != null) {
      users[userId] = u.copyWith(role: role);
    }
  }

  @override
  Future<void> incrementApprovedRants(String userId, {Transaction? txn}) async {}
  @override
  Future<int> getUserCount() async => users.length;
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
  Future<void> markAsRead(String id, {Transaction? txn}) async {
    final idx = notifs.indexWhere((n) => n.id == id);
    if (idx != -1) {
      notifs[idx] = notifs[idx].copyWith(isRead: true);
    }
  }
  @override
  Future<void> markAllAsRead(String userId, {Transaction? txn}) async {
    for (int i = 0; i < notifs.length; i++) {
      if (notifs[i].userId == userId) {
        notifs[i] = notifs[i].copyWith(isRead: true);
      }
    }
  }
  @override
  Future<void> deleteNotification(String id, {Transaction? txn}) async => notifs.removeWhere((n) => n.id == id);
}

void main() {
  group('Phase 7 AdminService & Notification Center Tests', () {
    late FakeUserRepository userRepo;
    late FakeLogRepository logRepo;
    late FakeNotificationRepository notifRepo;
    late NotificationService notifService;
    late AdminService adminService;

    late UserModel adminUser;
    late UserModel regularUser;
    late UserModel moderatorUser;

    setUp(() async {
      userRepo = FakeUserRepository();
      logRepo = FakeLogRepository();
      notifRepo = FakeNotificationRepository();
      notifService = NotificationService(notificationRepository: notifRepo);

      adminService = AdminService(
        userRepository: userRepo,
        logRepository: logRepo,
        notificationService: notifService,
      );

      adminUser = UserModel(
        id: 'admin_root',
        username: 'head_referee',
        email: 'admin@court.com',
        passwordHash: 'hash',
        salt: 'salt',
        role: UserRole.admin,
        createdAt: DateTime.now(),
      );
      await userRepo.createUser(adminUser);

      regularUser = UserModel(
        id: 'player_01',
        username: 'kitchen_violator',
        email: 'player@court.com',
        passwordHash: 'hash',
        salt: 'salt',
        role: UserRole.user,
        createdAt: DateTime.now(),
      );
      await userRepo.createUser(regularUser);

      moderatorUser = UserModel(
        id: 'mod_01',
        username: 'line_judge',
        email: 'judge@court.com',
        passwordHash: 'hash',
        salt: 'salt',
        role: UserRole.moderator,
        createdAt: DateTime.now(),
      );
      await userRepo.createUser(moderatorUser);
    });

    test('Non-admin users are strictly blocked from admin operations', () async {
      expect(
        () => adminService.changeRole(
          admin: regularUser, // regular user
          targetUserId: moderatorUser.id,
          newRole: UserRole.user,
        ),
        throwsA(isA<UnauthorizedAdminException>()),
      );

      expect(
        () => adminService.listUsers(admin: moderatorUser), // mod is not admin
        throwsA(isA<UnauthorizedAdminException>()),
      );
    });

    test('Admin promotes a regular user to moderator: role updates, logs action, and notifies user', () async {
      await adminService.changeRole(
        admin: adminUser,
        targetUserId: regularUser.id,
        newRole: UserRole.moderator,
        reason: 'Demonstrated exceptional sportsmanship and fair play',
      );

      final updated = userRepo.users[regularUser.id];
      expect(updated, isNotNull);
      // Role is now moderator
      expect(updated!.role, equals(UserRole.moderator));
      expect(updated.isModerator, isTrue);

      // Action logged
      expect(logRepo.logs.any((l) => l.action == 'change_role' && l.targetUserId == regularUser.id), isTrue);

      // User received system notification
      expect(notifRepo.notifs.any((n) => n.userId == regularUser.id && n.type == NotificationType.system), isTrue);
    });

    test('Admin cannot demote or ban themselves', () async {
      expect(
        () => adminService.changeRole(
          admin: adminUser,
          targetUserId: adminUser.id, // self demote
          newRole: UserRole.user,
        ),
        throwsA(isA<ArgumentError>()),
      );

      expect(
        () => adminService.banUser(
          admin: adminUser,
          targetUserId: adminUser.id, // self ban
          reason: 'Testing self ban',
        ),
        throwsA(isA<ArgumentError>()),
      );

      expect(
        () => adminService.suspendUser(
          admin: adminUser,
          targetUserId: adminUser.id, // self suspend
          duration: const Duration(days: 3),
          reason: 'Testing self suspend',
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('Admin can suspend user for custom duration and unsuspend them', () async {
      // Suspend for 14 days
      await adminService.suspendUser(
        admin: adminUser,
        targetUserId: regularUser.id,
        duration: const Duration(days: 14),
        reason: 'Hostile conduct toward tournament organizers',
      );

      final suspended = userRepo.users[regularUser.id];
      expect(suspended!.status, equals(UserStatus.suspended));
      expect(suspended.isSuspended, isTrue);
      expect(suspended.suspendedUntil, isNotNull);
      final daysDiff = suspended.suspendedUntil!.difference(DateTime.now()).inDays;
      expect(daysDiff, inInclusiveRange(13, 14));

      // Notification delivered
      expect(notifRepo.notifs.any((n) => n.userId == regularUser.id && n.type == NotificationType.suspension), isTrue);

      // Now unsuspend
      await adminService.unsuspendUser(
        admin: adminUser,
        targetUserId: regularUser.id,
        reason: 'Apology accepted',
      );

      final unsuspended = userRepo.users[regularUser.id];
      expect(unsuspended!.status, equals(UserStatus.active));
      expect(unsuspended.isSuspended, isFalse);
      expect(unsuspended.suspendedUntil, isNull);
    });

    test('Admin can ban user permanently', () async {
      await adminService.banUser(
        admin: adminUser,
        targetUserId: regularUser.id,
        reason: 'Severe profanity and violent threats',
      );

      final banned = userRepo.users[regularUser.id];
      expect(banned!.status, equals(UserStatus.banned));
      expect(banned.isBanned, isTrue);
      expect(logRepo.logs.any((l) => l.action == 'ban' && l.targetUserId == regularUser.id), isTrue);
    });

    test('Notification center tracks unread counts, mark-as-read, and mark-all-read', () async {
      // Create 3 notifications for regularUser
      final n1 = AppNotificationModel(
        id: 'n1',
        userId: regularUser.id,
        type: NotificationType.reaction,
        message: 'Player reacted to your rant',
        createdAt: DateTime.now(),
      );
      final n2 = AppNotificationModel(
        id: 'n2',
        userId: regularUser.id,
        type: NotificationType.comment,
        message: 'Player commented on your rant',
        createdAt: DateTime.now(),
      );
      final n3 = AppNotificationModel(
        id: 'n3',
        userId: regularUser.id,
        type: NotificationType.warning,
        message: 'Friendly court warning',
        createdAt: DateTime.now(),
      );
      await notifRepo.createNotification(n1);
      await notifRepo.createNotification(n2);
      await notifRepo.createNotification(n3);

      // Initial unread count is 3
      var unread = await notifService.getUnreadCount(regularUser.id);
      expect(unread, equals(3));

      // Mark 1 as read
      await notifService.markAsRead(n1.id);
      unread = await notifService.getUnreadCount(regularUser.id);
      expect(unread, equals(2));

      // Mark all read
      await notifService.markAllAsRead(regularUser.id);
      unread = await notifService.getUnreadCount(regularUser.id);
      expect(unread, equals(0));
    });
  });
}
