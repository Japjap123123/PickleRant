import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/models.dart';

enum RantSort {
  newest,
  mostReacted,
  mostCommented;
}

abstract class RantRepository {
  Future<RantModel?> getRantById(String id, {String? currentUserId, bool showRealAuthor = false});
  Future<List<RantModel>> getFeed({
    String? currentUserId,
    MoodTag? mood,
    RantCategory? category,
    RantSort sort = RantSort.newest,
    int limit = 10,
    int offset = 0,
    bool showRealAuthor = false,
  });
  Future<RantModel?> getRantOfTheWeek({String? currentUserId, bool showRealAuthor = false});
  Future<List<RantModel>> searchRants({
    required String query,
    String? currentUserId,
    MoodTag? mood,
    RantCategory? category,
    String? courtName,
    SkillLevel? authorSkillLevel,
    int? minIntensity,
    int? maxIntensity,
    int limit = 20,
    int offset = 0,
    bool showRealAuthor = false,
  });
  Future<List<RantModel>> getUserRants(String userId, {String? currentUserId, bool showRealAuthor = false});
  Future<List<RantModel>> getSavedRants(String userId, {bool showRealAuthor = false});
  Future<List<RantModel>> getPendingRants({int limit = 50, int offset = 0, bool showRealAuthor = true});
  Future<void> createRant(RantModel rant, {Transaction? txn});
  Future<void> updateRant(RantModel rant, {Transaction? txn});
  Future<void> updateRantStatus(
    String rantId,
    RantStatus status, {
    String? removalReason,
    Transaction? txn,
  });
  Future<void> deleteRant(String rantId, {Transaction? txn});
  Future<List<Map<String, dynamic>>> getCourtLeaderboard({int limit = 10});
  Future<Map<String, int>> getRantCountsByMood();
  Future<Map<String, int>> getRantCountsByCategory();
  Future<Map<String, int>> getUserStats(String userId);
}

class SqliteRantRepository implements RantRepository {
  final DatabaseHelper _dbHelper;

  SqliteRantRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  @override
  Future<RantModel?> getRantById(String id, {String? currentUserId, bool showRealAuthor = false}) async {
    final db = await _dbHelper.database;
    final rants = await _fetchRantsWithAggregates(
      db,
      whereClause: 'r.id = ?',
      whereArgs: [id],
      currentUserId: currentUserId,
      showRealAuthor: showRealAuthor,
      limit: 1,
    );
    if (rants.isEmpty) return null;
    return rants.first;
  }

  @override
  Future<List<RantModel>> getFeed({
    String? currentUserId,
    MoodTag? mood,
    RantCategory? category,
    RantSort sort = RantSort.newest,
    int limit = 10,
    int offset = 0,
    bool showRealAuthor = false,
  }) async {
    final db = await _dbHelper.database;
    final where = <String>["r.status = 'approved'"];
    final args = <dynamic>[];

    if (mood != null) {
      where.add('r.mood_tag = ?');
      args.add(mood.toMap());
    }
    if (category != null) {
      where.add('r.category = ?');
      args.add(category.toMap());
    }

    String orderBy;
    switch (sort) {
      case RantSort.mostReacted:
        orderBy = 'reaction_count DESC, r.created_at DESC';
        break;
      case RantSort.mostCommented:
        orderBy = 'comment_count DESC, r.created_at DESC';
        break;
      case RantSort.newest:
        orderBy = 'r.created_at DESC';
        break;
    }

    return await _fetchRantsWithAggregates(
      db,
      whereClause: where.join(' AND '),
      whereArgs: args,
      orderBy: orderBy,
      limit: limit,
      offset: offset,
      currentUserId: currentUserId,
      showRealAuthor: showRealAuthor,
    );
  }

  @override
  Future<RantModel?> getRantOfTheWeek({String? currentUserId, bool showRealAuthor = false}) async {
    final db = await _dbHelper.database;
    // Rant of the week: approved rant with highest engagement (reactions + comments)
    final rants = await _fetchRantsWithAggregates(
      db,
      whereClause: "r.status = 'approved'",
      orderBy: '(reaction_count * 2 + comment_count * 3) DESC, r.created_at DESC',
      limit: 1,
      currentUserId: currentUserId,
      showRealAuthor: showRealAuthor,
    );
    if (rants.isEmpty) return null;
    return rants.first;
  }

  @override
  Future<List<RantModel>> searchRants({
    required String query,
    String? currentUserId,
    MoodTag? mood,
    RantCategory? category,
    String? courtName,
    SkillLevel? authorSkillLevel,
    int? minIntensity,
    int? maxIntensity,
    int limit = 20,
    int offset = 0,
    bool showRealAuthor = false,
  }) async {
    final db = await _dbHelper.database;
    final where = <String>["r.status = 'approved'"];
    final args = <dynamic>[];

    if (query.trim().isNotEmpty) {
      where.add('(r.title LIKE ? OR r.body LIKE ? OR r.court_name LIKE ? OR (r.is_anonymous = 0 AND u.username LIKE ?))');
      final term = '%${query.trim()}%';
      args.addAll([term, term, term, term]);
    }
    if (mood != null) {
      where.add('r.mood_tag = ?');
      args.add(mood.toMap());
    }
    if (category != null) {
      where.add('r.category = ?');
      args.add(category.toMap());
    }
    if (authorSkillLevel != null) {
      where.add('u.skill_level = ?');
      args.add(authorSkillLevel.toMap());
    }
    if (courtName != null && courtName.trim().isNotEmpty) {
      where.add('r.court_name LIKE ?');
      args.add('%${courtName.trim()}%');
    }
    if (minIntensity != null) {
      where.add('r.intensity >= ?');
      args.add(minIntensity);
    }
    if (maxIntensity != null) {
      where.add('r.intensity <= ?');
      args.add(maxIntensity);
    }

    return await _fetchRantsWithAggregates(
      db,
      whereClause: where.join(' AND '),
      whereArgs: args,
      orderBy: 'r.created_at DESC',
      limit: limit,
      offset: offset,
      currentUserId: currentUserId,
      showRealAuthor: showRealAuthor,
    );
  }

  @override
  Future<List<RantModel>> getUserRants(String userId, {String? currentUserId, bool showRealAuthor = false}) async {
    final db = await _dbHelper.database;
    final isOwner = currentUserId == userId;
    final whereClause = isOwner
        ? 'r.author_id = ?'
        : "r.author_id = ? AND r.status = 'approved' AND r.is_anonymous = 0";

    return await _fetchRantsWithAggregates(
      db,
      whereClause: whereClause,
      whereArgs: [userId],
      orderBy: 'r.created_at DESC',
      currentUserId: currentUserId,
      showRealAuthor: showRealAuthor || isOwner,
    );
  }

  @override
  Future<List<RantModel>> getSavedRants(String userId, {bool showRealAuthor = false}) async {
    final db = await _dbHelper.database;
    return await _fetchRantsWithAggregates(
      db,
      joinClause: 'INNER JOIN bookmarks b ON b.rant_id = r.id AND b.user_id = ?',
      joinArgs: [userId],
      whereClause: "r.status = 'approved'",
      orderBy: 'b.created_at DESC',
      currentUserId: userId,
      showRealAuthor: showRealAuthor,
    );
  }

  @override
  Future<List<RantModel>> getPendingRants({int limit = 50, int offset = 0, bool showRealAuthor = true}) async {
    final db = await _dbHelper.database;
    return await _fetchRantsWithAggregates(
      db,
      whereClause: "r.status = 'pending'",
      orderBy: 'r.created_at ASC',
      limit: limit,
      offset: offset,
      showRealAuthor: showRealAuthor,
    );
  }

  @override
  Future<void> createRant(RantModel rant, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.insert('rants', rant.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> updateRant(RantModel rant, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.update(
      'rants',
      rant.toMap(),
      where: 'id = ?',
      whereArgs: [rant.id],
    );
  }

  @override
  Future<void> updateRantStatus(
    String rantId,
    RantStatus status, {
    String? removalReason,
    Transaction? txn,
  }) async {
    final executor = txn ?? await _dbHelper.database;
    final updates = <String, dynamic>{
      'status': status.toMap(),
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (removalReason != null) {
      updates['removal_reason'] = removalReason;
    }
    await executor.update(
      'rants',
      updates,
      where: 'id = ?',
      whereArgs: [rantId],
    );
  }

  @override
  Future<void> deleteRant(String rantId, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.delete('rants', where: 'id = ?', whereArgs: [rantId]);
  }

  @override
  Future<List<Map<String, dynamic>>> getCourtLeaderboard({int limit = 10}) async {
    final db = await _dbHelper.database;
    final results = await db.rawQuery('''
      SELECT 
        court_name, 
        COUNT(*) as rant_count, 
        AVG(intensity) as avg_intensity,
        SUM(CASE WHEN mood_tag = 'Salty' THEN 1 ELSE 0 END) as salty_count,
        SUM(CASE WHEN mood_tag = 'Victory' THEN 1 ELSE 0 END) as victory_count
      FROM rants
      WHERE court_name IS NOT NULL AND TRIM(court_name) != '' AND status = 'approved'
      GROUP BY court_name
      ORDER BY rant_count DESC
      LIMIT ?
    ''', [limit]);
    return results;
  }

  @override
  Future<Map<String, int>> getRantCountsByMood() async {
    final db = await _dbHelper.database;
    final results = await db.rawQuery('''
      SELECT mood_tag, COUNT(*) as count
      FROM rants
      GROUP BY mood_tag
    ''');
    final map = <String, int>{};
    for (final row in results) {
      final mood = row['mood_tag'] as String;
      final count = (row['count'] as num).toInt();
      map[mood] = count;
    }
    return map;
  }

  @override
  Future<Map<String, int>> getRantCountsByCategory() async {
    final db = await _dbHelper.database;
    final results = await db.rawQuery('''
      SELECT category, COUNT(*) as count
      FROM rants
      GROUP BY category
    ''');
    final map = <String, int>{};
    for (final row in results) {
      final cat = row['category'] as String;
      final count = (row['count'] as num).toInt();
      map[cat] = count;
    }
    return map;
  }

  @override
  Future<Map<String, int>> getUserStats(String userId) async {
    final db = await _dbHelper.database;
    final rantsCountRes = await db.rawQuery(
      'SELECT COUNT(*) as count FROM rants WHERE author_id = ?',
      [userId],
    );
    final totalRants = Sqflite.firstIntValue(rantsCountRes) ?? 0;

    final approvedRes = await db.rawQuery(
      "SELECT COUNT(*) as count FROM rants WHERE author_id = ? AND status = 'approved'",
      [userId],
    );
    final approvedRants = Sqflite.firstIntValue(approvedRes) ?? 0;

    final reactionsRes = await db.rawQuery('''
      SELECT COUNT(*) as count 
      FROM reactions rx 
      JOIN rants r ON r.id = rx.rant_id 
      WHERE r.author_id = ?
    ''', [userId]);
    final reactionsReceived = Sqflite.firstIntValue(reactionsRes) ?? 0;

    return {
      'totalRants': totalRants,
      'approvedRants': approvedRants,
      'reactionsReceived': reactionsReceived,
    };
  }

  /// Internal helper to assemble joined rant models with reactions, counts, author info, and bookmarks
  Future<List<RantModel>> _fetchRantsWithAggregates(
    Database db, {
    String? joinClause,
    List<dynamic> joinArgs = const [],
    String? whereClause,
    List<dynamic> whereArgs = const [],
    String? orderBy,
    int? limit,
    int? offset,
    String? currentUserId,
    bool showRealAuthor = false,
  }) async {
    final query = '''
      SELECT 
        r.*,
        u.username as author_username,
        u.avatar_path as author_avatar,
        u.role as author_role,
        (SELECT COUNT(*) FROM comments c WHERE c.rant_id = r.id AND c.status = 'visible') as comment_count,
        (SELECT COUNT(*) FROM reactions rx WHERE rx.rant_id = r.id) as reaction_count,
        ${currentUserId != null ? "(SELECT rx.type FROM reactions rx WHERE rx.rant_id = r.id AND rx.user_id = '$currentUserId') as user_reaction," : "NULL as user_reaction,"}
        ${currentUserId != null ? "(SELECT COUNT(*) FROM bookmarks bm WHERE bm.rant_id = r.id AND bm.user_id = '$currentUserId') as is_bookmarked" : "0 as is_bookmarked"}
      FROM rants r
      JOIN users u ON u.id = r.author_id
      ${joinClause ?? ''}
      ${whereClause != null ? 'WHERE $whereClause' : ''}
      ${orderBy != null ? 'ORDER BY $orderBy' : ''}
      ${limit != null ? 'LIMIT $limit' : ''}
      ${offset != null ? 'OFFSET $offset' : ''}
    ''';

    final totalArgs = [...joinArgs, ...whereArgs];
    final rows = await db.rawQuery(query, totalArgs);
    if (rows.isEmpty) return [];

    final rantIds = rows.map((r) => r['id'] as String).toList();
    final reactionBreakdowns = await _getReactionsForRantList(db, rantIds);

    return rows.map((row) {
      final rantId = row['id'] as String;
      final isAnonymous = (row['is_anonymous'] as num) == 1;

      // Anonymity rule: hide author identity in public UI, but reveal to mods/admins or if showRealAuthor is true
      final effectiveUsername = (isAnonymous && !showRealAuthor)
          ? 'Anonymous Dink'
          : row['author_username'] as String?;
      final effectiveAvatar = (isAnonymous && !showRealAuthor)
          ? null
          : row['author_avatar'] as String?;
      final effectiveRole = (isAnonymous && !showRealAuthor)
          ? null
          : (row['author_role'] != null ? UserRole.fromMap(row['author_role'] as String) : null);

      final userRxStr = row['user_reaction'] as String?;
      final userRx = userRxStr != null ? ReactionType.fromMap(userRxStr) : null;
      final bookmarked = (row['is_bookmarked'] as num?) == 1;
      final comments = (row['comment_count'] as num?)?.toInt() ?? 0;

      return RantModel.fromMap(
        row,
        reactions: reactionBreakdowns[rantId] ?? {},
        userReaction: userRx,
        comments: comments,
        bookmarked: bookmarked,
        authorName: effectiveUsername,
        authorAvatar: effectiveAvatar,
        role: effectiveRole,
      );
    }).toList();
  }

  Future<Map<String, Map<ReactionType, int>>> _getReactionsForRantList(
    Database db,
    List<String> rantIds,
  ) async {
    if (rantIds.isEmpty) return {};
    final placeholders = List.filled(rantIds.length, '?').join(',');
    final rows = await db.rawQuery('''
      SELECT rant_id, type, COUNT(*) as count
      FROM reactions
      WHERE rant_id IN ($placeholders)
      GROUP BY rant_id, type
    ''', rantIds);

    final result = <String, Map<ReactionType, int>>{};
    for (final row in rows) {
      final rantId = row['rant_id'] as String;
      final type = ReactionType.fromMap(row['type'] as String);
      final count = (row['count'] as num).toInt();
      result.putIfAbsent(rantId, () => {})[type] = count;
    }
    return result;
  }
}
