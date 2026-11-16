import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/models.dart';

abstract class NotificationRepository {
  Future<void> createNotification(AppNotificationModel notif, {Transaction? txn});
  Future<List<AppNotificationModel>> getUserNotifications(String userId, {int limit = 50, int offset = 0});
  Future<int> getUnreadCount(String userId);
  Future<void> markAsRead(String id, {Transaction? txn});
  Future<void> markAllAsRead(String userId, {Transaction? txn});
  Future<void> deleteNotification(String id, {Transaction? txn});
}

class SqliteNotificationRepository implements NotificationRepository {
  final DatabaseHelper _dbHelper;

  SqliteNotificationRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  @override
  Future<void> createNotification(AppNotificationModel notif, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.insert('notifications', notif.toMap());
  }

  @override
  Future<List<AppNotificationModel>> getUserNotifications(
    String userId, {
    int limit = 50,
    int offset = 0,
  }) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'notifications',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
      limit: limit,
      offset: offset,
    );
    return rows.map((r) => AppNotificationModel.fromMap(r)).toList();
  }

  @override
  Future<int> getUnreadCount(String userId) async {
    final db = await _dbHelper.database;
    final res = await db.rawQuery(
      'SELECT COUNT(*) as count FROM notifications WHERE user_id = ? AND is_read = 0',
      [userId],
    );
    return Sqflite.firstIntValue(res) ?? 0;
  }

  @override
  Future<void> markAsRead(String id, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.update(
      'notifications',
      {'is_read': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> markAllAsRead(String userId, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.update(
      'notifications',
      {'is_read': 1},
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  @override
  Future<void> deleteNotification(String id, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.delete(
      'notifications',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
