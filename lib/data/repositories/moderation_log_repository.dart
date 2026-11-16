import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/models.dart';

abstract class ModerationLogRepository {
  Future<void> logAction(ModerationLogModel log, {Transaction? txn});
  Future<List<ModerationLogModel>> getAllLogs({int limit = 50, int offset = 0});
  Future<List<ModerationLogModel>> getLogsForUser(String userId);
}

class SqliteModerationLogRepository implements ModerationLogRepository {
  final DatabaseHelper _dbHelper;

  SqliteModerationLogRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  @override
  Future<void> logAction(ModerationLogModel log, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.insert('moderation_logs', log.toMap());
  }

  @override
  Future<List<ModerationLogModel>> getAllLogs({int limit = 50, int offset = 0}) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('''
      SELECT 
        l.*,
        u_mod.username as moderator_username,
        u_tgt.username as target_username
      FROM moderation_logs l
      JOIN users u_mod ON u_mod.id = l.moderator_id
      JOIN users u_tgt ON u_tgt.id = l.target_user_id
      ORDER BY l.created_at DESC
      LIMIT $limit OFFSET $offset
    ''');

    return rows.map((r) => ModerationLogModel.fromMap(r)).toList();
  }

  @override
  Future<List<ModerationLogModel>> getLogsForUser(String userId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('''
      SELECT 
        l.*,
        u_mod.username as moderator_username,
        u_tgt.username as target_username
      FROM moderation_logs l
      JOIN users u_mod ON u_mod.id = l.moderator_id
      JOIN users u_tgt ON u_tgt.id = l.target_user_id
      WHERE l.target_user_id = ?
      ORDER BY l.created_at DESC
    ''', [userId]);

    return rows.map((r) => ModerationLogModel.fromMap(r)).toList();
  }
}
