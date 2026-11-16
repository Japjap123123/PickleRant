import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/models.dart';

abstract class UserRepository {
  Future<UserModel?> getUserById(String id);
  Future<UserModel?> getUserByEmail(String email);
  Future<UserModel?> getUserByUsername(String username);
  Future<void> createUser(UserModel user, {Transaction? txn});
  Future<void> updateUser(UserModel user, {Transaction? txn});
  Future<List<UserModel>> getAllUsers({
    String? query,
    UserRole? role,
    UserStatus? status,
    int limit = 50,
    int offset = 0,
  });
  Future<void> updateStrikes(String userId, int strikes, {Transaction? txn});
  Future<void> updateStatus(
    String userId,
    UserStatus status, {
    DateTime? suspendedUntil,
    Transaction? txn,
  });
  Future<void> updateRole(String userId, UserRole role, {Transaction? txn});
  Future<void> incrementApprovedRants(String userId, {Transaction? txn});
  Future<int> getUserCount();
}

class SqliteUserRepository implements UserRepository {
  final DatabaseHelper _dbHelper;

  SqliteUserRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  @override
  Future<UserModel?> getUserById(String id) async {
    final db = await _dbHelper.database;
    final results = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (results.isEmpty) return null;
    return UserModel.fromMap(results.first);
  }

  @override
  Future<UserModel?> getUserByEmail(String email) async {
    final db = await _dbHelper.database;
    final results = await db.query(
      'users',
      where: 'LOWER(email) = ?',
      whereArgs: [email.toLowerCase().trim()],
      limit: 1,
    );
    if (results.isEmpty) return null;
    return UserModel.fromMap(results.first);
  }

  @override
  Future<UserModel?> getUserByUsername(String username) async {
    final db = await _dbHelper.database;
    final results = await db.query(
      'users',
      where: 'LOWER(username) = ?',
      whereArgs: [username.toLowerCase().trim()],
      limit: 1,
    );
    if (results.isEmpty) return null;
    return UserModel.fromMap(results.first);
  }

  @override
  Future<void> createUser(UserModel user, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.insert(
      'users',
      user.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> updateUser(UserModel user, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.update(
      'users',
      user.toMap(),
      where: 'id = ?',
      whereArgs: [user.id],
    );
  }

  @override
  Future<List<UserModel>> getAllUsers({
    String? query,
    UserRole? role,
    UserStatus? status,
    int limit = 50,
    int offset = 0,
  }) async {
    final db = await _dbHelper.database;
    final whereClauses = <String>[];
    final whereArgs = <dynamic>[];

    if (query != null && query.trim().isNotEmpty) {
      whereClauses.add('(username LIKE ? OR email LIKE ?)');
      final term = '%${query.trim()}%';
      whereArgs.addAll([term, term]);
    }
    if (role != null) {
      whereClauses.add('role = ?');
      whereArgs.add(role.toMap());
    }
    if (status != null) {
      whereClauses.add('status = ?');
      whereArgs.add(status.toMap());
    }

    final where = whereClauses.isNotEmpty ? whereClauses.join(' AND ') : null;

    final results = await db.query(
      'users',
      where: where,
      whereArgs: whereArgs.isNotEmpty ? whereArgs : null,
      orderBy: 'created_at DESC',
      limit: limit,
      offset: offset,
    );

    return results.map((m) => UserModel.fromMap(m)).toList();
  }

  @override
  Future<void> updateStrikes(String userId, int strikes, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.update(
      'users',
      {'strikes': strikes},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  @override
  Future<void> updateStatus(
    String userId,
    UserStatus status, {
    DateTime? suspendedUntil,
    Transaction? txn,
  }) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.update(
      'users',
      {
        'status': status.toMap(),
        'suspended_until': suspendedUntil?.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  @override
  Future<void> updateRole(String userId, UserRole role, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.update(
      'users',
      {'role': role.toMap()},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  @override
  Future<void> incrementApprovedRants(String userId, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.rawUpdate('''
      UPDATE users
      SET approved_rant_count = approved_rant_count + 1
      WHERE id = ?
    ''', [userId]);
  }

  @override
  Future<int> getUserCount() async {
    final db = await _dbHelper.database;
    final res = await db.rawQuery('SELECT COUNT(*) as count FROM users');
    return Sqflite.firstIntValue(res) ?? 0;
  }
}
