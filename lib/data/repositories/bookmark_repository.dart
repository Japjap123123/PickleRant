import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/models.dart';

abstract class BookmarkRepository {
  Future<bool> isBookmarked(String userId, String rantId);
  Future<bool> toggleBookmark(String userId, String rantId, {Transaction? txn});
  Future<List<String>> getBookmarkedRantIds(String userId);
}

class SqliteBookmarkRepository implements BookmarkRepository {
  final DatabaseHelper _dbHelper;

  SqliteBookmarkRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  @override
  Future<bool> isBookmarked(String userId, String rantId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'bookmarks',
      where: 'user_id = ? AND rant_id = ?',
      whereArgs: [userId, rantId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  @override
  Future<bool> toggleBookmark(String userId, String rantId, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    final exists = await isBookmarked(userId, rantId);
    if (exists) {
      await executor.delete(
        'bookmarks',
        where: 'user_id = ? AND rant_id = ?',
        whereArgs: [userId, rantId],
      );
      return false;
    } else {
      final model = BookmarkModel(
        userId: userId,
        rantId: rantId,
        createdAt: DateTime.now(),
      );
      await executor.insert('bookmarks', model.toMap());
      return true;
    }
  }

  @override
  Future<List<String>> getBookmarkedRantIds(String userId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'bookmarks',
      columns: ['rant_id'],
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows.map((r) => r['rant_id'] as String).toList();
  }
}
