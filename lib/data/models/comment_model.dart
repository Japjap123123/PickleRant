import 'enums.dart';

class CommentModel {
  final String id;
  final String rantId;
  final String authorId;
  final String? parentCommentId;
  final String body;
  final CommentStatus status;
  final DateTime createdAt;

  // Joined UI fields
  final String? authorUsername;
  final String? authorAvatarPath;
  final UserRole? authorRole;
  final List<CommentModel> replies;

  const CommentModel({
    required this.id,
    required this.rantId,
    required this.authorId,
    this.parentCommentId,
    required this.body,
    this.status = CommentStatus.visible,
    required this.createdAt,
    this.authorUsername,
    this.authorAvatarPath,
    this.authorRole,
    this.replies = const [],
  });

  bool get isRemoved => status == CommentStatus.removed;

  CommentModel copyWith({
    String? id,
    String? rantId,
    String? authorId,
    String? parentCommentId,
    String? body,
    CommentStatus? status,
    DateTime? createdAt,
    String? authorUsername,
    String? authorAvatarPath,
    UserRole? authorRole,
    List<CommentModel>? replies,
  }) {
    return CommentModel(
      id: id ?? this.id,
      rantId: rantId ?? this.rantId,
      authorId: authorId ?? this.authorId,
      parentCommentId: parentCommentId ?? this.parentCommentId,
      body: body ?? this.body,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      authorUsername: authorUsername ?? this.authorUsername,
      authorAvatarPath: authorAvatarPath ?? this.authorAvatarPath,
      authorRole: authorRole ?? this.authorRole,
      replies: replies ?? this.replies,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'rant_id': rantId,
      'author_id': authorId,
      'parent_comment_id': parentCommentId,
      'body': body,
      'status': status.toMap(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory CommentModel.fromMap(
    Map<String, dynamic> map, {
    String? authorName,
    String? authorAvatar,
    UserRole? role,
    List<CommentModel> replies = const [],
  }) {
    final profile = map['profiles'] is Map
        ? Map<String, dynamic>.from(map['profiles'] as Map)
        : null;

    final resolvedName = authorName ??
        (map['author_username'] as String?) ??
        (profile?['username'] as String?);
    final resolvedAvatar = authorAvatar ??
        (map['author_avatar_url'] as String?) ??
        (map['author_avatar'] as String?) ??
        (profile?['avatar_url'] as String?);
    final rawRole = map['author_role'] ?? profile?['role'];
    final resolvedRole =
        role ?? (rawRole != null ? UserRole.fromMap(rawRole as String) : null);

    return CommentModel(
      id: map['id'] as String,
      rantId: map['rant_id'] as String,
      authorId: map['author_id'] as String,
      parentCommentId: map['parent_comment_id'] as String?,
      body: map['body'] as String,
      status: CommentStatus.fromMap(map['status'] as String?),
      createdAt: DateTime.parse(map['created_at'] as String),
      authorUsername: resolvedName,
      authorAvatarPath: resolvedAvatar,
      authorRole: resolvedRole,
      replies: replies,
    );
  }
}
