import 'package:supabase_flutter/supabase_flutter.dart';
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
  Future<void> createRant(RantModel rant);
  Future<void> updateRant(RantModel rant);
  Future<void> updateRantStatus(
    String rantId,
    RantStatus status, {
    String? removalReason,
  });
  Future<void> deleteRant(String rantId);
  Future<List<Map<String, dynamic>>> getCourtLeaderboard({int limit = 10});
  Future<Map<String, int>> getRantCountsByMood();
  Future<Map<String, int>> getRantCountsByCategory();
  Future<Map<String, int>> getUserStats(String userId);
}

class SupabaseRantRepository implements RantRepository {
  final SupabaseClient? _client;

  SupabaseRantRepository({SupabaseClient? client}) : _client = _resolveClient(client);

  static SupabaseClient? _resolveClient(SupabaseClient? client) => client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  @override
  Future<RantModel?> getRantById(String id, {String? currentUserId, bool showRealAuthor = false}) async {
    final publicRow = await _supabase
        .from('rants_public')
        .select()
        .eq('id', id)
        .maybeSingle();

    if (publicRow != null) {
      return RantModel.fromMap(Map<String, dynamic>.from(publicRow));
    }

    final rawRow = await _supabase
        .from('rants')
        .select('*, profiles!rants_author_id_fkey(username, avatar_url, role, skill_level)')
        .eq('id', id)
        .maybeSingle();

    if (rawRow == null) return null;
    final hydrated = await _hydrateRawRants(
      [Map<String, dynamic>.from(rawRow)],
      currentUserId: currentUserId,
      showRealAuthor: showRealAuthor,
    );
    return hydrated.isNotEmpty ? hydrated.first : null;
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
    var query = _supabase.from('rants_public').select();

    if (mood != null) {
      query = query.eq('mood_tag', mood.toMap());
    }
    if (category != null) {
      query = query.eq('category', category.toMap());
    }

    PostgrestTransformBuilder<PostgrestList> ordered;
    switch (sort) {
      case RantSort.mostReacted:
        ordered = query
            .order('reaction_count', ascending: false)
            .order('created_at', ascending: false);
        break;
      case RantSort.mostCommented:
        ordered = query
            .order('comment_count', ascending: false)
            .order('created_at', ascending: false);
        break;
      case RantSort.newest:
        ordered = query.order('created_at', ascending: false);
        break;
    }

    final rows = await ordered.range(offset, offset + limit - 1);
    return (rows as List<dynamic>)
        .map((r) => RantModel.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  @override
  Future<RantModel?> getRantOfTheWeek({String? currentUserId, bool showRealAuthor = false}) async {
    final rows = await _supabase.rpc('get_rant_of_the_week');
    if (rows is List && rows.isNotEmpty) {
      return RantModel.fromMap(Map<String, dynamic>.from(rows.first as Map));
    }
    return null;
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
    var filter = _supabase.from('rants_public').select();

    final cleanQuery = query.trim();
    if (cleanQuery.isNotEmpty) {
      final cleanTerm = cleanQuery.startsWith('@') ? cleanQuery.substring(1) : cleanQuery;
      final safeTerm = cleanTerm.replaceAll(',', ' ').replaceAll('(', ' ').replaceAll(')', ' ').trim();
      if (safeTerm.isNotEmpty) {
        filter = filter.or(
          'title.ilike.%$safeTerm%,body.ilike.%$safeTerm%,court_name.ilike.%$safeTerm%,author_username.ilike.%$safeTerm%',
        );
      }
    }

    if (mood != null) {
      filter = filter.eq('mood_tag', mood.toMap());
    }
    if (category != null) {
      filter = filter.eq('category', category.toMap());
    }
    if (authorSkillLevel != null) {
      filter = filter.eq('author_skill_level', authorSkillLevel.toMap());
    }
    if (courtName != null && courtName.trim().isNotEmpty) {
      filter = filter.ilike('court_name', '%${courtName.trim()}%');
    }
    if (minIntensity != null) {
      filter = filter.gte('intensity', minIntensity);
    }
    if (maxIntensity != null) {
      filter = filter.lte('intensity', maxIntensity);
    }

    final rows = await filter
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);

    return (rows as List<dynamic>)
        .map((r) => RantModel.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  @override
  Future<List<RantModel>> getUserRants(String userId, {String? currentUserId, bool showRealAuthor = false}) async {
    final isOwner = currentUserId != null && currentUserId == userId;

    if (isOwner || showRealAuthor) {
      final rows = await _supabase
          .from('rants')
          .select('*, profiles!rants_author_id_fkey(username, avatar_url, role, skill_level)')
          .eq('author_id', userId)
          .order('created_at', ascending: false);

      final rawList = (rows as List<dynamic>)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();

      return await _hydrateRawRants(
        rawList,
        currentUserId: currentUserId,
        showRealAuthor: true,
      );
    }

    final rows = await _supabase
        .from('rants_public')
        .select()
        .eq('author_id', userId)
        .eq('is_anonymous', false)
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map((r) => RantModel.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  @override
  Future<List<RantModel>> getSavedRants(String userId, {bool showRealAuthor = false}) async {
    final bookmarkRows = await _supabase
        .from('bookmarks')
        .select('rant_id, created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    final bmList = bookmarkRows as List<dynamic>;
    if (bmList.isEmpty) return [];

    final rantIds = bmList.map((b) => (b as Map)['rant_id'] as String).toList();
    final rantsRows = await _supabase
        .from('rants_public')
        .select()
        .inFilter('id', rantIds);

    final byId = <String, RantModel>{};
    for (final row in (rantsRows as List<dynamic>)) {
      final model = RantModel.fromMap(
        Map<String, dynamic>.from(row as Map),
        bookmarked: true,
      );
      byId[model.id] = model;
    }

    return rantIds.where(byId.containsKey).map((id) => byId[id]!).toList();
  }

  @override
  Future<List<RantModel>> getPendingRants({int limit = 50, int offset = 0, bool showRealAuthor = true}) async {
    final rows = await _supabase
        .from('rants')
        .select('*, profiles!rants_author_id_fkey(username, avatar_url, role, skill_level)')
        .eq('status', 'pending')
        .order('created_at', ascending: true)
        .range(offset, offset + limit - 1);

    final rawList = (rows as List<dynamic>)
        .map((r) => Map<String, dynamic>.from(r as Map))
        .toList();

    return await _hydrateRawRants(
      rawList,
      showRealAuthor: showRealAuthor,
    );
  }

  @override
  Future<void> createRant(RantModel rant) async {
    await _supabase.rpc('create_rant', params: {
      'p_title': rant.title,
      'p_body': rant.body,
      'p_mood_tag': rant.moodTag.toMap(),
      'p_category': rant.category.toMap(),
      'p_intensity': rant.intensity,
      'p_court_name': rant.courtName,
      'p_image_url': rant.imagePath,
      'p_is_anonymous': rant.isAnonymous,
    });
  }

  @override
  Future<void> updateRant(RantModel rant) async {
    await _supabase.rpc('edit_rant', params: {
      'p_rant_id': rant.id,
      'p_title': rant.title,
      'p_body': rant.body,
      'p_mood_tag': rant.moodTag.toMap(),
      'p_category': rant.category.toMap(),
      'p_intensity': rant.intensity,
      'p_court_name': rant.courtName,
      'p_image_url': rant.imagePath,
      'p_is_anonymous': rant.isAnonymous,
    });
  }

  @override
  Future<void> updateRantStatus(
    String rantId,
    RantStatus status, {
    String? removalReason,
  }) async {
    if (status == RantStatus.approved) {
      await _supabase.rpc('approve_rant', params: {'p_rant_id': rantId});
    } else if (status == RantStatus.removed) {
      await _supabase.rpc('remove_rant', params: {
        'p_rant_id': rantId,
        'p_reason': removalReason ?? 'Removed by moderator',
        'p_with_strike': false,
      });
    }
  }

  @override
  Future<void> deleteRant(String rantId) async {
    await _supabase.from('rants').delete().eq('id', rantId);
  }

  @override
  Future<List<Map<String, dynamic>>> getCourtLeaderboard({int limit = 10}) async {
    final rows = await _supabase.rpc('get_court_leaderboard', params: {'p_limit': limit});
    if (rows is List) {
      return rows.map((r) => Map<String, dynamic>.from(r as Map)).toList();
    }
    return [];
  }

  @override
  Future<Map<String, int>> getRantCountsByMood() async {
    final rows = await _supabase.rpc('get_rants_per_mood');
    final map = <String, int>{};
    if (rows is List) {
      for (final row in rows) {
        final m = Map<String, dynamic>.from(row as Map);
        map[m['mood_tag'] as String] = (m['count'] as num).toInt();
      }
    }
    return map;
  }

  @override
  Future<Map<String, int>> getRantCountsByCategory() async {
    final rows = await _supabase.rpc('get_rants_per_category');
    final map = <String, int>{};
    if (rows is List) {
      for (final row in rows) {
        final m = Map<String, dynamic>.from(row as Map);
        map[m['category'] as String] = (m['count'] as num).toInt();
      }
    }
    return map;
  }

  @override
  Future<Map<String, int>> getUserStats(String userId) async {
    final currentUid = _supabase.auth.currentUser?.id;
    final isOwner = currentUid != null && currentUid == userId;

    if (isOwner) {
      final userRants = await _supabase
          .from('rants')
          .select('id, status')
          .eq('author_id', userId);
      final list = userRants as List<dynamic>;
      final totalRants = list.length;
      final approvedRants = list.where((r) => (r as Map)['status'] == 'approved').length;

      int reactionsReceived = 0;
      if (list.isNotEmpty) {
        final ids = list.map((r) => (r as Map)['id'] as String).toList();
        final rxRows = await _supabase
            .from('reactions')
            .select('id')
            .inFilter('rant_id', ids);
        reactionsReceived = (rxRows as List).length;
      }

      return {
        'totalRants': totalRants,
        'approvedRants': approvedRants,
        'reactionsReceived': reactionsReceived,
      };
    } else {
      final publicRants = await _supabase
          .from('rants_public')
          .select('id, reaction_count')
          .eq('author_id', userId)
          .eq('is_anonymous', false);
      final list = publicRants as List<dynamic>;
      final count = list.length;
      final rxSum = list.fold<int>(
        0,
        (sum, r) => sum + (((r as Map)['reaction_count'] as num?)?.toInt() ?? 0),
      );

      return {
        'totalRants': count,
        'approvedRants': count,
        'reactionsReceived': rxSum,
      };
    }
  }

  Future<List<RantModel>> _hydrateRawRants(
    List<Map<String, dynamic>> rawRows, {
    String? currentUserId,
    bool showRealAuthor = true,
  }) async {
    if (rawRows.isEmpty) return [];

    final rantIds = rawRows.map((r) => r['id'] as String).toList();

    final rxRows = await _supabase
        .from('reactions')
        .select('rant_id, user_id, type')
        .inFilter('rant_id', rantIds);

    final rxCountsByRant = <String, Map<ReactionType, int>>{};
    final userRxByRant = <String, ReactionType>{};
    final uid = currentUserId ?? _supabase.auth.currentUser?.id;

    for (final rx in (rxRows as List<dynamic>)) {
      final m = Map<String, dynamic>.from(rx as Map);
      final rId = m['rant_id'] as String;
      final type = ReactionType.fromMap(m['type'] as String?);
      final counts = rxCountsByRant.putIfAbsent(rId, () => {});
      counts[type] = (counts[type] ?? 0) + 1;

      if (uid != null && m['user_id'] == uid) {
        userRxByRant[rId] = type;
      }
    }

    final cmtRows = await _supabase
        .from('comments')
        .select('rant_id')
        .inFilter('rant_id', rantIds)
        .eq('status', 'visible');

    final cmtCountByRant = <String, int>{};
    for (final c in (cmtRows as List<dynamic>)) {
      final rId = (c as Map)['rant_id'] as String;
      cmtCountByRant[rId] = (cmtCountByRant[rId] ?? 0) + 1;
    }

    final bookmarkedSet = <String>{};
    if (uid != null) {
      final bmRows = await _supabase
          .from('bookmarks')
          .select('rant_id')
          .eq('user_id', uid)
          .inFilter('rant_id', rantIds);
      for (final bm in (bmRows as List<dynamic>)) {
        bookmarkedSet.add((bm as Map)['rant_id'] as String);
      }
    }

    return rawRows.map((row) {
      final rId = row['id'] as String;
      final isAnon = row['is_anonymous'] == true || row['is_anonymous'] == 1;
      final profile = row['profiles'] is Map
          ? Map<String, dynamic>.from(row['profiles'] as Map)
          : null;

      final authorName = (isAnon && !showRealAuthor)
          ? 'Anonymous Dinker'
          : (profile?['username'] as String?);
      final authorAvatar = (isAnon && !showRealAuthor)
          ? null
          : (profile?['avatar_url'] as String?);
      final authorRole = (isAnon && !showRealAuthor)
          ? null
          : (profile?['role'] != null ? UserRole.fromMap(profile!['role'] as String) : null);

      return RantModel.fromMap(
        row,
        reactions: rxCountsByRant[rId] ?? const {},
        userReaction: userRxByRant[rId],
        comments: cmtCountByRant[rId] ?? 0,
        bookmarked: bookmarkedSet.contains(rId),
        authorName: authorName,
        authorAvatar: authorAvatar,
        role: authorRole,
      );
    }).toList();
  }
}
