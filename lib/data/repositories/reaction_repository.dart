import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../database/database_helper.dart';
import '../models/models.dart';

abstract class ReactionRepository {
  Future<ReactionModel?> getReaction(String rantId, String userId);
  Future<ReactionType?> toggleReaction(String rantId, String userId, ReactionType type, {Transaction? txn});
  Future<void> removeReaction(String rantId, String userId, {Transaction? txn});
  Future<Map<ReactionType, int>> getReactionCounts(String rantId);
}

class SqliteReactionRepository implements ReactionRepository {
  final DatabaseHelper _dbHelper;
  final Uuid _uuid = const Uuid();

  SqliteReactionRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  @override
  Future<ReactionModel?> getReaction(String rantId, String userId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'reactions',
      where: 'rant_id = ? AND user_id = ?',
      whereArgs: [rantId, userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return ReactionModel.fromMap(rows.first);
  }

  @override
  Future<ReactionType?> toggleReaction(
    String rantId,
    String userId,
    ReactionType type, {
    Transaction? txn,
  }) async {
    final executor = txn ?? await _dbHelper.database;

    final existing = await executor.query(
      'reactions',
      where: 'rant_id = ? AND user_id = ?',
      whereArgs: [rantId, userId],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      final currentType = ReactionType.fromMap(existing.first['type'] as String);
      if (currentType == type) {
        // Tapping the same removes it
        await executor.delete(
          'reactions',
          where: 'rant_id = ? AND user_id = ?',
          whereArgs: [rantId, userId],
        );
        return null;
      } else {
        // Tapping different switches it
        await executor.update(
          'reactions',
          {'type': type.toMap()},
          where: 'rant_id = ? AND user_id = ?',
          whereArgs: [rantId, userId],
        );
        return type;
      }
    } else {
      // New reaction
      final model = ReactionModel(
        id: _uuid.v4(),
        rantId: rantId,
        userId: userId,
        type: type,
        createdAt: DateTime.now(),
      );
      await executor.insert('reactions', model.toMap());
      return type;
    }
  }

  @override
  Future<void> removeReaction(String rantId, String userId, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.delete(
      'reactions',
      where: 'rant_id = ? AND user_id = ?',
      whereArgs: [rantId, userId],
    );
  }

  @override
  Future<Map<ReactionType, int>> getReactionCounts(String rantId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('''
      SELECT type, COUNT(*) as count
      FROM reactions
      WHERE rant_id = ?
      GROUP BY type
    ''', [rantId]);

    final map = <ReactionType, int>{};
    for (final r in rows) {
      final type = ReactionType.fromMap(r['type'] as String);
      map[type] = (r['count'] as num).toInt();
    }
    return map;
  }
}
