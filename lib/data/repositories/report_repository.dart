import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';

abstract class ReportRepository {
  Future<void> createReport(ReportModel report);
  Future<bool> hasUserReported(String reporterId, ReportTargetType targetType, String targetId);
  Future<List<ReportModel>> getReports({ReportStatus? status, int limit = 50, int offset = 0});
  Future<List<Map<String, dynamic>>> getReportsGroupedByTarget({ReportStatus? status});
  Future<List<ReportModel>> getReportsForTarget(ReportTargetType targetType, String targetId);
  Future<void> updateReportStatus(String reportId, ReportStatus status);
  Future<void> updateReportsStatusForTarget(
    ReportTargetType targetType,
    String targetId,
    ReportStatus status,
  );
  Future<List<Map<String, dynamic>>> getReportsPerDay({int days = 7});
  Future<List<Map<String, dynamic>>> getTopReportedUsers({int limit = 5});
  Future<int> getOpenReportCount();
}

class SupabaseReportRepository implements ReportRepository {
  final SupabaseClient? _client;

  SupabaseReportRepository({SupabaseClient? client}) : _client = _resolveClient(client);

  static SupabaseClient? _resolveClient(SupabaseClient? client) => client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  @override
  Future<void> createReport(ReportModel report) async {
    await _supabase.from('reports').insert({
      'reporter_id': report.reporterId,
      'target_type': report.targetType.toMap(),
      'target_id': report.targetId,
      'reason': report.reason.toMap(),
      'note': report.note,
      'status': 'open',
    });
  }

  @override
  Future<bool> hasUserReported(String reporterId, ReportTargetType targetType, String targetId) async {
    try {
      final res = await _supabase.rpc('has_user_reported', params: {
        'p_target_type': targetType.toMap(),
        'p_target_id': targetId,
      });
      if (res is bool) return res;
    } catch (_) {}
    return false;
  }

  @override
  Future<List<ReportModel>> getReports({ReportStatus? status, int limit = 50, int offset = 0}) async {
    var filter = _supabase
        .from('reports')
        .select('*, reporter:profiles!reports_reporter_id_fkey(username)');

    if (status != null) {
      filter = filter.eq('status', status.toMap());
    }

    final rows = await filter
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);

    final rawList = (rows as List<dynamic>)
        .map((r) => Map<String, dynamic>.from(r as Map))
        .toList();

    final enriched = await _enrichReportTargets(rawList);
    return enriched.map((r) => ReportModel.fromMap(r)).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getReportsGroupedByTarget({ReportStatus? status}) async {
    var filter = _supabase.from('reports').select();

    if (status != null) {
      filter = filter.eq('status', status.toMap());
    }

    final rows = await filter.order('created_at', ascending: false);
    final rawList = (rows as List<dynamic>)
        .map((r) => Map<String, dynamic>.from(r as Map))
        .toList();

    if (rawList.isEmpty) return [];

    final grouped = <String, Map<String, dynamic>>{};
    for (final r in rawList) {
      final tType = r['target_type'] as String;
      final tId = r['target_id'] as String;
      final key = '$tType:$tId';
      final createdAt = r['created_at'] as String;

      if (!grouped.containsKey(key)) {
        grouped[key] = {
          'target_type': tType,
          'target_id': tId,
          'report_count': 1,
          'latest_report_time': createdAt,
        };
      } else {
        grouped[key]!['report_count'] = (grouped[key]!['report_count'] as int) + 1;
        final existingLatest = grouped[key]!['latest_report_time'] as String;
        if (createdAt.compareTo(existingLatest) > 0) {
          grouped[key]!['latest_report_time'] = createdAt;
        }
      }
    }

    final enrichedGroups = await _enrichReportTargets(grouped.values.toList());
    enrichedGroups.sort((a, b) {
      final cmpCount = (b['report_count'] as int).compareTo(a['report_count'] as int);
      if (cmpCount != 0) return cmpCount;
      return (b['latest_report_time'] as String).compareTo(a['latest_report_time'] as String);
    });

    return enrichedGroups;
  }

  @override
  Future<List<ReportModel>> getReportsForTarget(ReportTargetType targetType, String targetId) async {
    final rows = await _supabase
        .from('reports')
        .select('*, reporter:profiles!reports_reporter_id_fkey(username)')
        .eq('target_type', targetType.toMap())
        .eq('target_id', targetId)
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map((r) => ReportModel.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  @override
  Future<void> updateReportStatus(String reportId, ReportStatus status) async {
    await _supabase
        .from('reports')
        .update({'status': status.toMap()})
        .eq('id', reportId);
  }

  @override
  Future<void> updateReportsStatusForTarget(
    ReportTargetType targetType,
    String targetId,
    ReportStatus status,
  ) async {
    if (status == ReportStatus.dismissed) {
      await _supabase.rpc('dismiss_reports', params: {
        'p_target_type': targetType.toMap(),
        'p_target_id': targetId,
      });
    } else {
      await _supabase
          .from('reports')
          .update({'status': status.toMap()})
          .eq('target_type', targetType.toMap())
          .eq('target_id', targetId);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getReportsPerDay({int days = 7}) async {
    final rows = await _supabase.rpc('get_reports_per_day', params: {'p_days': days});
    if (rows is List) {
      return rows.map((r) => Map<String, dynamic>.from(r as Map)).toList();
    }
    return [];
  }

  @override
  Future<List<Map<String, dynamic>>> getTopReportedUsers({int limit = 5}) async {
    final rows = await _supabase.rpc('get_top_reported_users', params: {'p_limit': limit});
    if (rows is List) {
      return rows.map((r) => Map<String, dynamic>.from(r as Map)).toList();
    }
    return [];
  }

  @override
  Future<int> getOpenReportCount() async {
    final rows = await _supabase
        .from('reports')
        .select('id')
        .eq('status', 'open');
    return (rows as List).length;
  }

  Future<List<Map<String, dynamic>>> _enrichReportTargets(List<Map<String, dynamic>> items) async {
    if (items.isEmpty) return items;

    final rantIds = items
        .where((i) => i['target_type'] == 'rant')
        .map((i) => i['target_id'] as String)
        .toSet()
        .toList();
    final commentIds = items
        .where((i) => i['target_type'] == 'comment')
        .map((i) => i['target_id'] as String)
        .toSet()
        .toList();

    final rantInfo = <String, Map<String, dynamic>>{};
    if (rantIds.isNotEmpty) {
      final rRows = await _supabase
          .from('rants')
          .select('id, title, author_id, profiles!rants_author_id_fkey(username)')
          .inFilter('id', rantIds);
      for (final r in (rRows as List<dynamic>)) {
        final m = Map<String, dynamic>.from(r as Map);
        rantInfo[m['id'] as String] = m;
      }
    }

    final commentInfo = <String, Map<String, dynamic>>{};
    if (commentIds.isNotEmpty) {
      final cRows = await _supabase
          .from('comments')
          .select('id, body, author_id, profiles!comments_author_id_fkey(username)')
          .inFilter('id', commentIds);
      for (final c in (cRows as List<dynamic>)) {
        final m = Map<String, dynamic>.from(c as Map);
        commentInfo[m['id'] as String] = m;
      }
    }

    return items.map((item) {
      final copy = Map<String, dynamic>.from(item);
      final tType = copy['target_type'] as String?;
      final tId = copy['target_id'] as String?;
      if (tType == 'rant' && tId != null && rantInfo.containsKey(tId)) {
        final r = rantInfo[tId]!;
        final prof = r['profiles'] is Map ? Map<String, dynamic>.from(r['profiles'] as Map) : null;
        copy['target_snippet'] = r['title'];
        copy['author_id'] = r['author_id'];
        copy['author_username'] = prof?['username'];
      } else if (tType == 'comment' && tId != null && commentInfo.containsKey(tId)) {
        final c = commentInfo[tId]!;
        final prof = c['profiles'] is Map ? Map<String, dynamic>.from(c['profiles'] as Map) : null;
        copy['target_snippet'] = c['body'];
        copy['author_id'] = c['author_id'];
        copy['author_username'] = prof?['username'];
      }
      return copy;
    }).toList();
  }
}
