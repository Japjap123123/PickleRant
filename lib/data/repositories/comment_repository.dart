import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/models.dart';

abstract class CommentRepository {
  Future<List<CommentModel>> getCommentsByRantId(String rantId, {bool includeRemoved = false});
  Future<CommentModel?> getCommentById(String id);
  Future<void> createComment(CommentModel comment, {Transaction? txn});
  Future<void> updateCommentStatus(String commentId, CommentStatus status, {Transaction? txn});
  Future<void> deleteComment(String commentId, {Transaction? txn});
  Future<int> getCommentCountForRant(String rantId);
  Future<List<CommentModel>> getUserComments(String userId, {int limit = 20});
}

class SqliteCommentRepository implements CommentRepository {
  final DatabaseHelper _dbHelper;

  SqliteCommentRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  @override
  Future<List<CommentModel>> getCommentsByRantId(String rantId, {bool includeRemoved = false}) async {
    final db = await _dbHelper.database;
    final where = includeRemoved ? 'c.rant_id = ?' : "c.rant_id = ? AND c.status = 'visible'";

    final rows = await db.rawQuery('''
      SELECT 
        c.*,
        u.username as author_username,
        u.avatar_path as author_avatar,
        u.role as author_role
      FROM comments c
      JOIN users u ON u.id = c.author_id
      WHERE $where
      ORDER BY c.created_at ASC
    ''', [rantId]);

    final allComments = rows.map((r) => CommentModel.fromMap(r)).toList();

    // Organize into threaded hierarchy: top-level comments and nested replies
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
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('''
      SELECT 
        c.*,
        u.username as author_username,
        u.avatar_path as author_avatar,
        u.role as author_role
      FROM comments c
      JOIN users u ON u.id = c.author_id
      WHERE c.id = ?
      LIMIT 1
    ''', [id]);
    if (rows.isEmpty) return null;
    return CommentModel.fromMap(rows.first);
  }

  @override
  Future<void> createComment(CommentModel comment, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.insert('comments', comment.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> updateCommentStatus(String commentId, CommentStatus status, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.update(
      'comments',
      {'status': status.toMap()},
      where: 'id = ?',
      whereArgs: [commentId],
    );
  }

  @override
  Future<void> deleteComment(String commentId, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.delete('comments', where: 'id = ?', whereArgs: [commentId]);
  }

  @override
  Future<int> getCommentCountForRant(String rantId) async {
    final db = await _dbHelper.database;
    final res = await db.rawQuery(
      "SELECT COUNT(*) as count FROM comments WHERE rant_id = ? AND status = 'visible'",
      [rantId],
    );
    return Sqflite.firstIntValue(res) ?? 0;
  }

  @override
  Future<List<CommentModel>> getUserComments(String userId, {int limit = 20}) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('''
      SELECT 
        c.*,
        u.username as author_username,
        u.avatar_path as author_avatar,
        u.role as author_role
      FROM comments c
      JOIN users u ON u.id = c.author_id
      WHERE c.author_id = ? AND c.status = 'visible'
      ORDER BY c.created_at DESC
      LIMIT ?
    ''', [userId, limit]);
    return rows.map((r) => CommentModel.fromMap(r)).toList();
  }
}
