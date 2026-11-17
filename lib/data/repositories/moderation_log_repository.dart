import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';

abstract class ModerationLogRepository {
  Future<void> logAction(ModerationLogModel log);
  Future<List<ModerationLogModel>> getAllLogs({int limit = 50, int offset = 0});
  Future<List<ModerationLogModel>> getLogsForUser(String userId);
}

class SupabaseModerationLogRepository implements ModerationLogRepository {
  final SupabaseClient? _client;

  SupabaseModerationLogRepository({SupabaseClient? client}) : _client = _resolveClient(client);

  static SupabaseClient? _resolveClient(SupabaseClient? client) => client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  @override
  Future<void> logAction(ModerationLogModel log) async {
    // Moderation logs are written atomically on the server by SECURITY DEFINER RPCs.
  }

  @override
  Future<List<ModerationLogModel>> getAllLogs({int limit = 50, int offset = 0}) async {
    final rows = await _supabase
        .from('moderation_logs')
        .select(
          '*, moderator:profiles!moderation_logs_moderator_id_fkey(username), target:profiles!moderation_logs_target_user_id_fkey(username)',
        )
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);

    return (rows as List<dynamic>)
        .map((r) => ModerationLogModel.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  @override
  Future<List<ModerationLogModel>> getLogsForUser(String userId) async {
    final rows = await _supabase
        .from('moderation_logs')
        .select(
          '*, moderator:profiles!moderation_logs_moderator_id_fkey(username), target:profiles!moderation_logs_target_user_id_fkey(username)',
        )
        .eq('target_user_id', userId)
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map((r) => ModerationLogModel.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  }
}
