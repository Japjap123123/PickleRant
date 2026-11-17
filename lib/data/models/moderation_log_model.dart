class ModerationLogModel {
  final String id;
  final String moderatorId;
  final String action; // approve, remove, warn, strike, suspend, unsuspend, ban, role_change, change_role, remove_comment, dismiss_reports
  final String targetUserId;
  final String? targetType; // rant, comment, user
  final String? targetId;
  final String? reason;
  final DateTime createdAt;

  // Joined UI fields
  final String? moderatorUsername;
  final String? targetUsername;

  const ModerationLogModel({
    required this.id,
    required this.moderatorId,
    required this.action,
    required this.targetUserId,
    this.targetType,
    this.targetId,
    this.reason,
    required this.createdAt,
    this.moderatorUsername,
    this.targetUsername,
  });

  ModerationLogModel copyWith({
    String? id,
    String? moderatorId,
    String? action,
    String? targetUserId,
    String? targetType,
    String? targetId,
    String? reason,
    DateTime? createdAt,
    String? moderatorUsername,
    String? targetUsername,
  }) {
    return ModerationLogModel(
      id: id ?? this.id,
      moderatorId: moderatorId ?? this.moderatorId,
      action: action ?? this.action,
      targetUserId: targetUserId ?? this.targetUserId,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      reason: reason ?? this.reason,
      createdAt: createdAt ?? this.createdAt,
      moderatorUsername: moderatorUsername ?? this.moderatorUsername,
      targetUsername: targetUsername ?? this.targetUsername,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'moderator_id': moderatorId,
      'action': action,
      'target_user_id': targetUserId,
      'target_type': targetType,
      'target_id': targetId,
      'reason': reason,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ModerationLogModel.fromMap(
    Map<String, dynamic> map, {
    String? modName,
    String? targetName,
  }) {
    final modProfile = map['moderator'] is Map
        ? Map<String, dynamic>.from(map['moderator'] as Map)
        : null;
    final targetProfile = map['target'] is Map
        ? Map<String, dynamic>.from(map['target'] as Map)
        : null;

    return ModerationLogModel(
      id: map['id'] as String,
      moderatorId: map['moderator_id'] as String,
      action: map['action'] as String,
      targetUserId: map['target_user_id'] as String,
      targetType: map['target_type'] as String?,
      targetId: map['target_id'] as String?,
      reason: map['reason'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      moderatorUsername: modName ??
          (map['moderator_username'] as String?) ??
          (modProfile?['username'] as String?),
      targetUsername: targetName ??
          (map['target_username'] as String?) ??
          (targetProfile?['username'] as String?),
    );
  }
}
