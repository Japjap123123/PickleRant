import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';

abstract class ReactionRepository {
  Future<ReactionModel?> getReaction(String rantId, String userId);
  Future<ReactionType?> toggleReaction(String rantId, String userId, ReactionType type);
  Future<void> removeReaction(String rantId, String userId);
  Future<Map<ReactionType, int>> getReactionCounts(String rantId);
}

class SupabaseReactionRepository implements ReactionRepository {
  final SupabaseClient? _client;

  SupabaseReactionRepository({SupabaseClient? client}) : _client = _resolveClient(client);

  static SupabaseClient? _resolveClient(SupabaseClient? client) => client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  @override
  Future<ReactionModel?> getReaction(String rantId, String userId) async {
    final row = await _supabase
        .from('reactions')
        .select()
        .eq('rant_id', rantId)
        .eq('user_id', userId)
        .maybeSingle();

    if (row == null) return null;
    return ReactionModel.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<ReactionType?> toggleReaction(
    String rantId,
    String userId,
    ReactionType type,
  ) async {
    final existing = await _supabase
        .from('reactions')
        .select()
        .eq('rant_id', rantId)
        .eq('user_id', userId)
        .maybeSingle();

    if (existing != null) {
      final currentType = ReactionType.fromMap(existing['type'] as String?);
      if (currentType == type) {
        await _supabase
            .from('reactions')
            .delete()
            .eq('rant_id', rantId)
            .eq('user_id', userId);
        return null;
      } else {
        await _supabase
            .from('reactions')
            .update({'type': type.toMap()})
            .eq('rant_id', rantId)
            .eq('user_id', userId);
        return type;
      }
    } else {
      await _supabase.from('reactions').insert({
        'rant_id': rantId,
        'user_id': userId,
        'type': type.toMap(),
      });
      return type;
    }
  }

  @override
  Future<void> removeReaction(String rantId, String userId) async {
    await _supabase
        .from('reactions')
        .delete()
        .eq('rant_id', rantId)
        .eq('user_id', userId);
  }

  @override
  Future<Map<ReactionType, int>> getReactionCounts(String rantId) async {
    final rows = await _supabase
        .from('reactions')
        .select('type')
        .eq('rant_id', rantId);

    final map = <ReactionType, int>{};
    for (final r in (rows as List<dynamic>)) {
      final type = ReactionType.fromMap((r as Map)['type'] as String?);
      map[type] = (map[type] ?? 0) + 1;
    }
    return map;
  }
}
