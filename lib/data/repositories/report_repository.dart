import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/models.dart';

abstract class ReportRepository {
  Future<void> createReport(ReportModel report, {Transaction? txn});
  Future<bool> hasUserReported(String reporterId, ReportTargetType targetType, String targetId);
  Future<List<ReportModel>> getReports({ReportStatus? status, int limit = 50, int offset = 0});
  Future<List<Map<String, dynamic>>> getReportsGroupedByTarget({ReportStatus? status});
  Future<List<ReportModel>> getReportsForTarget(ReportTargetType targetType, String targetId);
  Future<void> updateReportStatus(String reportId, ReportStatus status, {Transaction? txn});
  Future<void> updateReportsStatusForTarget(
    ReportTargetType targetType,
    String targetId,
    ReportStatus status, {
    Transaction? txn,
  });
  Future<List<Map<String, dynamic>>> getReportsPerDay({int days = 7});
  Future<List<Map<String, dynamic>>> getTopReportedUsers({int limit = 5});
  Future<int> getOpenReportCount();
}

class SqliteReportRepository implements ReportRepository {
  final DatabaseHelper _dbHelper;

  SqliteReportRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  @override
  Future<void> createReport(ReportModel report, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.insert('reports', report.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<bool> hasUserReported(String reporterId, ReportTargetType targetType, String targetId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'reports',
      where: 'reporter_id = ? AND target_type = ? AND target_id = ?',
      whereArgs: [reporterId, targetType.toMap(), targetId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  @override
  Future<List<ReportModel>> getReports({ReportStatus? status, int limit = 50, int offset = 0}) async {
    final db = await _dbHelper.database;
    final where = status != null ? 'r.status = ?' : null;
    final args = status != null ? [status.toMap()] : null;

    final rows = await db.rawQuery('''
      SELECT 
        r.*,
        u.username as reporter_username,
        CASE 
          WHEN r.target_type = 'rant' THEN (SELECT title FROM rants WHERE id = r.target_id)
          ELSE (SELECT body FROM comments WHERE id = r.target_id)
        END as target_snippet,
        CASE 
          WHEN r.target_type = 'rant' THEN (SELECT author_id FROM rants WHERE id = r.target_id)
          ELSE (SELECT author_id FROM comments WHERE id = r.target_id)
        END as author_id,
        CASE 
          WHEN r.target_type = 'rant' THEN (SELECT u2.username FROM rants rn JOIN users u2 ON u2.id = rn.author_id WHERE rn.id = r.target_id)
          ELSE (SELECT u3.username FROM comments cm JOIN users u3 ON u3.id = cm.author_id WHERE cm.id = r.target_id)
        END as author_username
      FROM reports r
      JOIN users u ON u.id = r.reporter_id
      ${where != null ? 'WHERE $where' : ''}
      ORDER BY r.created_at DESC
      LIMIT $limit OFFSET $offset
    ''', args);

    return rows.map((row) => ReportModel.fromMap(row)).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getReportsGroupedByTarget({ReportStatus? status}) async {
    final db = await _dbHelper.database;
    final where = status != null ? 'WHERE r.status = ?' : '';
    final args = status != null ? [status.toMap()] : null;

    final rows = await db.rawQuery('''
      SELECT 
        r.target_type,
        r.target_id,
        COUNT(*) as report_count,
        MAX(r.created_at) as latest_report_time,
        CASE 
          WHEN r.target_type = 'rant' THEN (SELECT title FROM rants WHERE id = r.target_id)
          ELSE (SELECT body FROM comments WHERE id = r.target_id)
        END as target_snippet,
        CASE 
          WHEN r.target_type = 'rant' THEN (SELECT author_id FROM rants WHERE id = r.target_id)
          ELSE (SELECT author_id FROM comments WHERE id = r.target_id)
        END as author_id,
        CASE 
          WHEN r.target_type = 'rant' THEN (SELECT u.username FROM rants rn JOIN users u ON u.id = rn.author_id WHERE rn.id = r.target_id)
          ELSE (SELECT u.username FROM comments cm JOIN users u ON u.id = cm.author_id WHERE cm.id = r.target_id)
        END as author_username
      FROM reports r
      $where
      GROUP BY r.target_type, r.target_id
      ORDER BY report_count DESC, latest_report_time DESC
    ''', args);

    return rows;
  }

  @override
  Future<List<ReportModel>> getReportsForTarget(ReportTargetType targetType, String targetId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('''
      SELECT 
        r.*,
        u.username as reporter_username
      FROM reports r
      JOIN users u ON u.id = r.reporter_id
      WHERE r.target_type = ? AND r.target_id = ?
      ORDER BY r.created_at DESC
    ''', [targetType.toMap(), targetId]);

    return rows.map((r) => ReportModel.fromMap(r)).toList();
  }

  @override
  Future<void> updateReportStatus(String reportId, ReportStatus status, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.update(
      'reports',
      {'status': status.toMap()},
      where: 'id = ?',
      whereArgs: [reportId],
    );
  }

  @override
  Future<void> updateReportsStatusForTarget(
    ReportTargetType targetType,
    String targetId,
    ReportStatus status, {
    Transaction? txn,
  }) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.update(
      'reports',
      {'status': status.toMap()},
      where: 'target_type = ? AND target_id = ?',
      whereArgs: [targetType.toMap(), targetId],
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getReportsPerDay({int days = 7}) async {
    final db = await _dbHelper.database;
    final results = await db.rawQuery('''
      SELECT SUBSTR(created_at, 1, 10) as report_date, COUNT(*) as count
      FROM reports
      GROUP BY SUBSTR(created_at, 1, 10)
      ORDER BY report_date DESC
      LIMIT ?
    ''', [days]);
    return results;
  }

  @override
  Future<List<Map<String, dynamic>>> getTopReportedUsers({int limit = 5}) async {
    final db = await _dbHelper.database;
    final results = await db.rawQuery('''
      SELECT 
        target_author_id as user_id,
        u.username,
        u.role,
        u.strikes,
        u.status,
        COUNT(*) as total_reports
      FROM (
        SELECT 
          CASE 
            WHEN r.target_type = 'rant' THEN (SELECT author_id FROM rants WHERE id = r.target_id)
            ELSE (SELECT author_id FROM comments WHERE id = r.target_id)
          END as target_author_id
        FROM reports r
      ) t
      JOIN users u ON u.id = t.target_author_id
      WHERE target_author_id IS NOT NULL
      GROUP BY target_author_id
      ORDER BY total_reports DESC
      LIMIT ?
    ''', [limit]);
    return results;
  }

  @override
  Future<int> getOpenReportCount() async {
    final db = await _dbHelper.database;
    final res = await db.rawQuery("SELECT COUNT(*) as count FROM reports WHERE status = 'open'");
    return Sqflite.firstIntValue(res) ?? 0;
  }
}
