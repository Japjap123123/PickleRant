import 'package:supabase_flutter/supabase_flutter.dart';

abstract class BookmarkRepository {
  Future<bool> isBookmarked(String userId, String rantId);
  Future<bool> toggleBookmark(String userId, String rantId);
  Future<List<String>> getBookmarkedRantIds(String userId);
}

class SupabaseBookmarkRepository implements BookmarkRepository {
  final SupabaseClient? _client;

  SupabaseBookmarkRepository({SupabaseClient? client}) : _client = _resolveClient(client);

  static SupabaseClient? _resolveClient(SupabaseClient? client) => client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  @override
  Future<bool> isBookmarked(String userId, String rantId) async {
    final row = await _supabase
        .from('bookmarks')
        .select('rant_id')
        .eq('user_id', userId)
        .eq('rant_id', rantId)
        .maybeSingle();
    return row != null;
  }

  @override
  Future<bool> toggleBookmark(String userId, String rantId) async {
    final exists = await isBookmarked(userId, rantId);
    if (exists) {
      await _supabase
          .from('bookmarks')
          .delete()
          .eq('user_id', userId)
          .eq('rant_id', rantId);
      return false;
    } else {
      await _supabase.from('bookmarks').insert({
        'user_id': userId,
        'rant_id': rantId,
      });
      return true;
    }
  }

  @override
  Future<List<String>> getBookmarkedRantIds(String userId) async {
    final rows = await _supabase
        .from('bookmarks')
        .select('rant_id')
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map((r) => (r as Map)['rant_id'] as String)
        .toList();
  }
}
