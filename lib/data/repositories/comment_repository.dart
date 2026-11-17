import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';

abstract class CommentRepository {
  Future<List<CommentModel>> getCommentsByRantId(String rantId, {bool includeRemoved = false});
  Future<CommentModel?> getCommentById(String id);
  Future<void> createComment(CommentModel comment);
  Future<void> updateCommentStatus(String commentId, CommentStatus status);
  Future<void> deleteComment(String commentId);
  Future<int> getCommentCountForRant(String rantId);
  Future<List<CommentModel>> getUserComments(String userId, {int limit = 20});
}

class SupabaseCommentRepository implements CommentRepository {
  final SupabaseClient? _client;

  SupabaseCommentRepository({SupabaseClient? client}) : _client = _resolveClient(client);

  static SupabaseClient? _resolveClient(SupabaseClient? client) => client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  @override
  Future<List<CommentModel>> getCommentsByRantId(String rantId, {bool includeRemoved = false}) async {
    var filter = _supabase
        .from('comments')
        .select('*, profiles!comments_author_id_fkey(username, avatar_url, role)')
        .eq('rant_id', rantId);

    if (!includeRemoved) {
      filter = filter.eq('status', 'visible');
    }

    final rows = await filter.order('created_at', ascending: true);
    final allComments = (rows as List<dynamic>)
        .map((r) => CommentModel.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();

    final topLevel = <CommentModel>[];
    final repliesMap = <String, List<CommentModel>>{};

    for (final c in allComments) {
      if (c.parentCommentId != null) {
        repliesMap.putIfAbsent(c.parentCommentId!, () => []).add(c);
      } else {
        topLevel.add(c);
      }
    }

    return topLevel.map((parent) {
      return parent.copyWith(replies: repliesMap[parent.id] ?? []);
    }).toList();
  }

  @override
  Future<CommentModel?> getCommentById(String id) async {
    final row = await _supabase
        .from('comments')
        .select('*, profiles!comments_author_id_fkey(username, avatar_url, role)')
        .eq('id', id)
        .maybeSingle();

    if (row == null) return null;
    return CommentModel.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<void> createComment(CommentModel comment) async {
    await _supabase.from('comments').insert({
      'id': comment.id,
      'rant_id': comment.rantId,
      'author_id': comment.authorId,
      'parent_comment_id': comment.parentCommentId,
      'body': comment.body,
      'status': 'visible',
    });
  }

  @override
  Future<void> updateCommentStatus(String commentId, CommentStatus status) async {
    if (status == CommentStatus.removed) {
      await _supabase.rpc('remove_comment', params: {
        'p_comment_id': commentId,
        'p_reason': 'Removed by moderator',
        'p_with_strike': false,
      });
    }
  }

  @override
  Future<void> deleteComment(String commentId) async {
    await _supabase.from('comments').delete().eq('id', commentId);
  }

  @override
  Future<int> getCommentCountForRant(String rantId) async {
    final rows = await _supabase
        .from('comments')
        .select('id')
        .eq('rant_id', rantId)
        .eq('status', 'visible');
    return (rows as List).length;
  }

  @override
  Future<List<CommentModel>> getUserComments(String userId, {int limit = 20}) async {
    final rows = await _supabase
        .from('comments')
        .select('*, profiles!comments_author_id_fkey(username, avatar_url, role)')
        .eq('author_id', userId)
        .eq('status', 'visible')
        .order('created_at', ascending: false)
        .limit(limit);

    return (rows as List<dynamic>)
        .map((r) => CommentModel.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  }
}
