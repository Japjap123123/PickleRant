import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:uuid/uuid.dart';
import '../data/models/models.dart';
import '../data/repositories/moderation_log_repository.dart';
import '../data/repositories/user_repository.dart';
import 'notification_service.dart';

class UnauthorizedAdminException implements Exception {
  final String message;
  const UnauthorizedAdminException([
    this.message = 'Access denied. Only system administrators can perform this action.',
  ]);

  @override
  String toString() => message;
}

class AdminService {
  final UserRepository _userRepository;
  final ModerationLogRepository _logRepository;
  final NotificationService _notificationService;
  final Uuid _uuid = const Uuid();

  AdminService({
    UserRepository? userRepository,
    ModerationLogRepository? logRepository,
    NotificationService? notificationService,
  })  : _userRepository = userRepository ?? SupabaseUserRepository(),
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
      _userRepository is SupabaseUserRepository && _supabaseClient != null;

  void _checkAdmin(UserModel admin) {
    if (!admin.isAdmin) {
      throw const UnauthorizedAdminException();
    }
  }

  /// Lists all users with optional search and role/status filters
  Future<List<UserModel>> listUsers({
    required UserModel admin,
    String? query,
    UserRole? role,
    UserStatus? status,
    int limit = 50,
    int offset = 0,
  }) async {
    _checkAdmin(admin);
    return await _userRepository.getAllUsers(
      query: query,
      role: role,
      status: status,
      limit: limit,
      offset: offset,
    );
  }

  /// Gets details for a specific user
  Future<UserModel?> getUserDetail({
    required UserModel admin,
    required String userId,
  }) async {
    _checkAdmin(admin);
    return await _userRepository.getUserById(userId);
  }

  /// Gets moderation logs related to a specific user
  Future<List<ModerationLogModel>> getUserModerationLogs({
    required UserModel admin,
    required String userId,
  }) async {
    _checkAdmin(admin);
    return await _logRepository.getLogsForUser(userId);
  }

  /// Changes a user's role via `admin_set_role` RPC. Admin cannot demote themselves.
  Future<void> changeRole({
    required UserModel admin,
    required String targetUserId,
    required UserRole newRole,
    String? reason,
  }) async {
    _checkAdmin(admin);
    if (admin.id == targetUserId && newRole != UserRole.admin) {
      throw ArgumentError('Admins cannot demote their own account.');
    }

    if (_useSupabaseRpc) {
      await _supabaseClient!.rpc('admin_set_role', params: {
        'p_user_id': targetUserId,
        'p_new_role': newRole.toMap(),
        'p_reason': reason,
      });
      return;
    }

    final targetUser = await _userRepository.getUserById(targetUserId);
    if (targetUser == null) throw ArgumentError('User not found.');

    await _userRepository.updateRole(targetUserId, newRole);

    final log = ModerationLogModel(
      id: _uuid.v4(),
      moderatorId: admin.id,
      action: 'change_role',
      targetUserId: targetUserId,
      targetType: 'user',
      targetId: targetUserId,
      reason: reason ?? 'Role updated to ${newRole.name.toUpperCase()} by court admin',
      createdAt: DateTime.now(),
    );
    await _logRepository.logAction(log);

    await _notificationService.notifyRoleChanged(
      userId: targetUserId,
      newRole: newRole,
      reason: reason,
    );
  }

  /// Suspends a user with custom duration via `admin_suspend` RPC. Admin cannot suspend themselves.
  Future<void> suspendUser({
    required UserModel admin,
    required String targetUserId,
    required Duration duration,
    required String reason,
  }) async {
    _checkAdmin(admin);
    if (admin.id == targetUserId) {
      throw ArgumentError('Admins cannot suspend their own account.');
    }

    if (_useSupabaseRpc) {
      await _supabaseClient!.rpc('admin_suspend', params: {
        'p_user_id': targetUserId,
        'p_days': duration.inDays.clamp(1, 365),
        'p_reason': reason,
      });
      return;
    }

    final targetUser = await _userRepository.getUserById(targetUserId);
    if (targetUser == null) throw ArgumentError('User not found.');

    final until = DateTime.now().add(duration);
    await _userRepository.updateStatus(
      targetUserId,
      UserStatus.suspended,
      suspendedUntil: until,
    );

    final log = ModerationLogModel(
      id: _uuid.v4(),
      moderatorId: admin.id,
      action: 'suspend',
      targetUserId: targetUserId,
      targetType: 'user',
      targetId: targetUserId,
      reason: 'Admin suspension (${duration.inDays} days): $reason',
      createdAt: DateTime.now(),
    );
    await _logRepository.logAction(log);

    await _notificationService.notifySuspension(
      userId: targetUserId,
      untilDate: until,
      reason: reason,
    );
  }

  /// Unsuspends a user via `admin_unsuspend` RPC.
  Future<void> unsuspendUser({
    required UserModel admin,
    required String targetUserId,
    String? reason,
  }) async {
    _checkAdmin(admin);

    if (_useSupabaseRpc) {
      await _supabaseClient!.rpc('admin_unsuspend', params: {
        'p_user_id': targetUserId,
        'p_reason': reason,
      });
      return;
    }

    final targetUser = await _userRepository.getUserById(targetUserId);
    if (targetUser == null) throw ArgumentError('User not found.');

    await _userRepository.updateStatus(
      targetUserId,
      UserStatus.active,
      suspendedUntil: null,
    );

    final log = ModerationLogModel(
      id: _uuid.v4(),
      moderatorId: admin.id,
      action: 'unsuspend',
      targetUserId: targetUserId,
      targetType: 'user',
      targetId: targetUserId,
      reason: reason ?? 'Court suspension lifted by administrator',
      createdAt: DateTime.now(),
    );
    await _logRepository.logAction(log);

    await _notificationService.notifyUnsuspended(
      userId: targetUserId,
      reason: reason,
    );
  }

  /// Permanently bans a user via `admin_ban` RPC. Admin cannot ban themselves.
  Future<void> banUser({
    required UserModel admin,
    required String targetUserId,
    required String reason,
  }) async {
    _checkAdmin(admin);
    if (admin.id == targetUserId) {
      throw ArgumentError('Admins cannot ban their own account.');
    }

    if (_useSupabaseRpc) {
      await _supabaseClient!.rpc('admin_ban', params: {
        'p_user_id': targetUserId,
        'p_reason': reason,
      });
      return;
    }

    final targetUser = await _userRepository.getUserById(targetUserId);
    if (targetUser == null) throw ArgumentError('User not found.');

    await _userRepository.updateStatus(
      targetUserId,
      UserStatus.banned,
      suspendedUntil: null,
    );

    final log = ModerationLogModel(
      id: _uuid.v4(),
      moderatorId: admin.id,
      action: 'ban',
      targetUserId: targetUserId,
      targetType: 'user',
      targetId: targetUserId,
      reason: reason,
      createdAt: DateTime.now(),
    );
    await _logRepository.logAction(log);

    await _notificationService.notifyBanned(
      userId: targetUserId,
      reason: reason,
    );
  }
}
