import 'enums.dart';

class AppNotificationModel {
  final String id;
  final String userId;
  final NotificationType type;
  final String message;
  final String? relatedRantId;
  final bool isRead;
  final DateTime createdAt;

  const AppNotificationModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.message,
    this.relatedRantId,
    this.isRead = false,
    required this.createdAt,
  });

  AppNotificationModel copyWith({
    String? id,
    String? userId,
    NotificationType? type,
    String? message,
    String? relatedRantId,
    bool? isRead,
    DateTime? createdAt,
  }) {
    return AppNotificationModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      message: message ?? this.message,
      relatedRantId: relatedRantId ?? this.relatedRantId,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'type': type.toMap(),
      'message': message,
      'related_rant_id': relatedRantId,
      'is_read': isRead ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory AppNotificationModel.fromMap(Map<String, dynamic> map) {
    final rawRead = map['is_read'];
    final resolvedRead = rawRead == true || (rawRead is num && rawRead == 1);

    return AppNotificationModel(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      type: NotificationType.fromMap(map['type'] as String?),
      message: map['message'] as String,
      relatedRantId: map['related_rant_id'] as String?,
      isRead: resolvedRead,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
