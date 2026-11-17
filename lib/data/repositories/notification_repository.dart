import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';

abstract class NotificationRepository {
  Future<void> createNotification(AppNotificationModel notif);
  Future<List<AppNotificationModel>> getUserNotifications(String userId, {int limit = 50, int offset = 0});
  Future<int> getUnreadCount(String userId);
  Future<void> markAsRead(String id);
  Future<void> markAllAsRead(String userId);
  Future<void> deleteNotification(String id);
}

class SupabaseNotificationRepository implements NotificationRepository {
  final SupabaseClient? _client;

  SupabaseNotificationRepository({SupabaseClient? client}) : _client = _resolveClient(client);

  static SupabaseClient? _resolveClient(SupabaseClient? client) => client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  @override
  Future<void> createNotification(AppNotificationModel notif) async {
    // Notifications are created on the server via DB triggers and SECURITY DEFINER RPCs.
  }

  @override
  Future<List<AppNotificationModel>> getUserNotifications(
    String userId, {
    int limit = 50,
    int offset = 0,
  }) async {
    final rows = await _supabase
        .from('notifications')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);

    return (rows as List<dynamic>)
        .map((r) => AppNotificationModel.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  @override
  Future<int> getUnreadCount(String userId) async {
    final rows = await _supabase
        .from('notifications')
        .select('id')
        .eq('user_id', userId)
        .eq('is_read', false);
    return (rows as List).length;
  }

  @override
  Future<void> markAsRead(String id) async {
    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('id', id);
  }

  @override
  Future<void> markAllAsRead(String userId) async {
    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }

  @override
  Future<void> deleteNotification(String id) async {
    await _supabase
        .from('notifications')
        .delete()
        .eq('id', id);
  }
}
