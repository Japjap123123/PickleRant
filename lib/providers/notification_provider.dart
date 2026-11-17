import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/models/models.dart';
import '../services/notification_service.dart';

class NotificationProvider extends ChangeNotifier {
  final NotificationService _notificationService;

  List<AppNotificationModel> _notifications = [];
  int _unreadCount = 0;
  bool _isLoading = false;
  String? _errorMessage;

  RealtimeChannel? _realtimeChannel;
  String? _subscribedUserId;

  NotificationProvider({NotificationService? notificationService})
      : _notificationService = notificationService ?? NotificationService();

  void _safeNotifyListeners() {
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  List<AppNotificationModel> get notifications => _notifications;
  int get unreadCount => _unreadCount;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get subscribedUserId => _subscribedUserId;

  SupabaseClient? get _supabase {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Subscribes to live Postgres Changes on `public.notifications` for `userId`.
  /// Automatically loads initial notifications if switching users.
  Future<void> ensureSubscribed(String? userId) async {
    if (userId == null || userId.isEmpty) {
      await unsubscribe();
      return;
    }

    if (_subscribedUserId == userId && _realtimeChannel != null) {
      return;
    }

    await unsubscribe(clearData: _subscribedUserId != userId);
    _subscribedUserId = userId;

    await loadNotifications(userId);

    final client = _supabase;
    if (client == null) return;

    final channel = client.channel('notifications_user_$userId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            final newRecord = payload.newRecord;
            if (newRecord.isEmpty) return;
            try {
              final notif = AppNotificationModel.fromMap(
                Map<String, dynamic>.from(newRecord),
              );
              final alreadyExists = _notifications.any((n) => n.id == notif.id);
              if (!alreadyExists) {
                _notifications = [notif, ..._notifications];
                if (!notif.isRead) {
                  _unreadCount += 1;
                }
                notifyListeners();
              }
            } catch (_) {
              refreshUnreadCount(userId);
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            final newRecord = payload.newRecord;
            if (newRecord.isNotEmpty) {
              try {
                final updated = AppNotificationModel.fromMap(
                  Map<String, dynamic>.from(newRecord),
                );
                final idx = _notifications.indexWhere((n) => n.id == updated.id);
                if (idx != -1) {
                  _notifications[idx] = updated;
                }
                _unreadCount = _notifications.where((n) => !n.isRead).length;
                notifyListeners();
                return;
              } catch (_) {}
            }
            refreshUnreadCount(userId);
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) {
            loadNotifications(userId);
          },
        )
        .subscribe();

    _realtimeChannel = channel;
  }

  /// Unsubscribes from the notifications Realtime channel and optionally clears state on logout.
  Future<void> unsubscribe({bool clearData = true}) async {
    final channel = _realtimeChannel;
    _realtimeChannel = null;
    _subscribedUserId = null;

    if (channel != null) {
      try {
        await _supabase?.removeChannel(channel);
      } catch (_) {}
    }

    if (clearData && (_notifications.isNotEmpty || _unreadCount != 0)) {
      _notifications = [];
      _unreadCount = 0;
      _errorMessage = null;
      notifyListeners();
    }
  }

  Future<void> loadNotifications(String userId) async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      _notifications = await _notificationService.getUserNotifications(userId);
      _unreadCount = await _notificationService.getUnreadCount(userId);
    } catch (_) {
      _errorMessage = 'No connection. Try again.';
    }

    _isLoading = false;
    _safeNotifyListeners();
  }

  Future<void> refreshUnreadCount(String userId) async {
    try {
      _unreadCount = await _notificationService.getUnreadCount(userId);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> markAsRead(String notificationId, String userId) async {
    try {
      await _notificationService.markAsRead(notificationId);
      final idx = _notifications.indexWhere((n) => n.id == notificationId);
      if (idx != -1) {
        _notifications[idx] = _notifications[idx].copyWith(isRead: true);
      }
      _unreadCount = await _notificationService.getUnreadCount(userId);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> markAllAsRead(String userId) async {
    try {
      await _notificationService.markAllAsRead(userId);
      _notifications = _notifications.map((n) => n.copyWith(isRead: true)).toList();
      _unreadCount = 0;
      notifyListeners();
    } catch (_) {}
  }

  @override
  void dispose() {
    final channel = _realtimeChannel;
    if (channel != null) {
      try {
        _supabase?.removeChannel(channel);
      } catch (_) {}
    }
    super.dispose();
  }
}
