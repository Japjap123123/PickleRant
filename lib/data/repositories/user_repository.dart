import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';

abstract class UserRepository {
  Future<UserModel?> getUserById(String id);
  Future<UserModel?> getUserByEmail(String email);
  Future<UserModel?> getUserByUsername(String username);
  Future<void> createUser(UserModel user);
  Future<void> updateUser(UserModel user);
  Future<List<UserModel>> getAllUsers({
    String? query,
    UserRole? role,
    UserStatus? status,
    int limit = 50,
    int offset = 0,
  });
  Future<void> updateStrikes(String userId, int strikes);
  Future<void> updateStatus(
    String userId,
    UserStatus status, {
    DateTime? suspendedUntil,
  });
  Future<void> updateRole(String userId, UserRole role);
  Future<void> incrementApprovedRants(String userId);
  Future<int> getUserCount();
}

class SupabaseUserRepository implements UserRepository {
  final SupabaseClient? _client;

  SupabaseUserRepository({SupabaseClient? client}) : _client = _resolveClient(client);

  static SupabaseClient? _resolveClient(SupabaseClient? client) => client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  String? _emailForUserId(String id) {
    try {
      final current = _supabase.auth.currentUser;
      if (current != null && current.id == id) {
        return current.email;
      }
    } catch (_) {}
    return null;
  }

  /// Checks if a username is available (works even when unauthenticated via SECURITY DEFINER RPC).
  Future<bool> isUsernameAvailable(String username) async {
    final clean = username.trim();
    if (clean.isEmpty) return false;
    try {
      final result = await _supabase.rpc(
        'is_username_available',
        params: {'p_username': clean},
      );
      if (result is bool) return result;
    } catch (_) {
      final existing = await getUserByUsername(clean);
      return existing == null;
    }
    return true;
  }

  @override
  Future<UserModel?> getUserById(String id) async {
    final data = await _supabase
        .from('profiles')
        .select()
        .eq('id', id)
        .maybeSingle();
    if (data == null) return null;
    return UserModel.fromMap(data, emailOverride: _emailForUserId(id));
  }

  @override
  Future<UserModel?> getUserByEmail(String email) async {
    final clean = email.trim().toLowerCase();
    try {
      final current = _supabase.auth.currentUser;
      if (current != null && current.email?.toLowerCase() == clean) {
        return await getUserById(current.id);
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<UserModel?> getUserByUsername(String username) async {
    final clean = username.trim();
    if (clean.isEmpty) return null;
    final data = await _supabase
        .from('profiles')
        .select()
        .ilike('username', clean)
        .maybeSingle();
    if (data == null) return null;
    final id = data['id'] as String;
    return UserModel.fromMap(data, emailOverride: _emailForUserId(id));
  }

  @override
  Future<void> createUser(UserModel user) async {
    await _supabase.from('profiles').upsert({
      'id': user.id,
      'username': user.username,
      'avatar_url': user.avatarPath,
      'bio': user.bio,
      'skill_level': user.skillLevel.toMap(),
      'favorite_paddle': user.favoritePaddle,
      'home_court': user.homeCourt,
    });
  }

  @override
  Future<void> updateUser(UserModel user) async {
    await _supabase
        .from('profiles')
        .update({
          'username': user.username,
          'bio': user.bio,
          'avatar_url': user.avatarPath,
          'skill_level': user.skillLevel.toMap(),
          'favorite_paddle': user.favoritePaddle,
          'home_court': user.homeCourt,
        })
        .eq('id', user.id);
  }

  @override
  Future<List<UserModel>> getAllUsers({
    String? query,
    UserRole? role,
    UserStatus? status,
    int limit = 50,
    int offset = 0,
  }) async {
    var filter = _supabase.from('profiles').select();

    if (query != null && query.trim().isNotEmpty) {
      filter = filter.ilike('username', '%${query.trim()}%');
    }
    if (role != null) {
      filter = filter.eq('role', role.toMap());
    }
    if (status != null) {
      filter = filter.eq('status', status.toMap());
    }

    final rows = await filter
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);

    return (rows as List<dynamic>)
        .map((r) {
          final map = Map<String, dynamic>.from(r as Map);
          final id = map['id'] as String;
          return UserModel.fromMap(map, emailOverride: _emailForUserId(id));
        })
        .toList();
  }

  @override
  Future<void> updateStrikes(String userId, int strikes) async {
    // Handled server-side via remove_rant / remove_comment RPCs
  }

  @override
  Future<void> updateStatus(
    String userId,
    UserStatus status, {
    DateTime? suspendedUntil,
  }) async {
    if (status == UserStatus.banned) {
      await _supabase.rpc('admin_ban', params: {
        'p_user_id': userId,
        'p_reason': 'Banned by administrator',
      });
    } else if (status == UserStatus.suspended) {
      final days = suspendedUntil != null
          ? suspendedUntil.difference(DateTime.now()).inDays.clamp(1, 365)
          : 7;
      await _supabase.rpc('admin_suspend', params: {
        'p_user_id': userId,
        'p_days': days,
        'p_reason': 'Suspended by administrator',
      });
    } else {
      await _supabase.rpc('admin_unsuspend', params: {
        'p_user_id': userId,
      });
    }
  }

  @override
  Future<void> updateRole(String userId, UserRole role) async {
    await _supabase.rpc('admin_set_role', params: {
      'p_user_id': userId,
      'p_new_role': role.toMap(),
    });
  }

  @override
  Future<void> incrementApprovedRants(String userId) async {
    // Handled server-side via approve_rant RPC
  }

  @override
  Future<int> getUserCount() async {
    final rows = await _supabase.from('profiles').select('id');
    return (rows as List).length;
  }
}
