import 'enums.dart';

class RantModel {
  final String id;
  final String authorId;
  final String title;
  final String body;
  final MoodTag moodTag;
  final RantCategory category;
  final int intensity; // 1-5
  final String? courtName;
  final String? imagePath;
  final bool isAnonymous;
  final RantStatus status;
  final bool flaggedOffTopic;
  final String? removalReason;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Joined/Aggregated UI fields
  final String? authorUsername;
  final String? authorAvatarPath;
  final UserRole? authorRole;
  final Map<ReactionType, int> reactionCounts;
  final ReactionType? userReaction;
  final int commentCount;
  final bool isBookmarked;

  const RantModel({
    required this.id,
    required this.authorId,
    required this.title,
    required this.body,
    required this.moodTag,
    required this.category,
    required this.intensity,
    this.courtName,
    this.imagePath,
    this.isAnonymous = false,
    this.status = RantStatus.pending,
    this.flaggedOffTopic = false,
    this.removalReason,
    required this.createdAt,
    required this.updatedAt,
    this.authorUsername,
    this.authorAvatarPath,
    this.authorRole,
    this.reactionCounts = const {},
    this.userReaction,
    this.commentCount = 0,
    this.isBookmarked = false,
  });

  int get totalReactions => reactionCounts.values.fold(0, (sum, val) => sum + val);

  RantModel copyWith({
    String? id,
    String? authorId,
    String? title,
    String? body,
    MoodTag? moodTag,
    RantCategory? category,
    int? intensity,
    String? courtName,
    String? imagePath,
    bool? isAnonymous,
    RantStatus? status,
    bool? flaggedOffTopic,
    String? removalReason,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? authorUsername,
    String? authorAvatarPath,
    UserRole? authorRole,
    Map<ReactionType, int>? reactionCounts,
    ReactionType? userReaction,
    bool clearUserReaction = false,
    int? commentCount,
    bool? isBookmarked,
  }) {
    return RantModel(
      id: id ?? this.id,
      authorId: authorId ?? this.authorId,
      title: title ?? this.title,
      body: body ?? this.body,
      moodTag: moodTag ?? this.moodTag,
      category: category ?? this.category,
      intensity: intensity ?? this.intensity,
      courtName: courtName ?? this.courtName,
      imagePath: imagePath ?? this.imagePath,
      isAnonymous: isAnonymous ?? this.isAnonymous,
      status: status ?? this.status,
      flaggedOffTopic: flaggedOffTopic ?? this.flaggedOffTopic,
      removalReason: removalReason ?? this.removalReason,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      authorUsername: authorUsername ?? this.authorUsername,
      authorAvatarPath: authorAvatarPath ?? this.authorAvatarPath,
      authorRole: authorRole ?? this.authorRole,
      reactionCounts: reactionCounts ?? this.reactionCounts,
      userReaction: clearUserReaction ? null : (userReaction ?? this.userReaction),
      commentCount: commentCount ?? this.commentCount,
      isBookmarked: isBookmarked ?? this.isBookmarked,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'author_id': authorId,
      'title': title,
      'body': body,
      'mood_tag': moodTag.toMap(),
      'category': category.toMap(),
      'intensity': intensity,
      'court_name': courtName,
      'image_path': imagePath,
      'is_anonymous': isAnonymous ? 1 : 0,
      'status': status.toMap(),
      'flagged_off_topic': flaggedOffTopic ? 1 : 0,
      'removal_reason': removalReason,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory RantModel.fromMap(
    Map<String, dynamic> map, {
    Map<ReactionType, int>? reactions,
    ReactionType? userReaction,
    int? comments,
    bool? bookmarked,
    String? authorName,
    String? authorAvatar,
    UserRole? role,
  }) {
    // Extract reactions from `rants_public` columns if not explicitly provided
    Map<ReactionType, int> resolvedReactions = reactions ?? const {};
    if (reactions == null &&
        (map.containsKey('pickle_power_count') ||
            map.containsKey('same_count') ||
            map.containsKey('haha_count') ||
            map.containsKey('paddle_down_count'))) {
      resolvedReactions = {
        if (((map['pickle_power_count'] as num?)?.toInt() ?? 0) > 0)
          ReactionType.picklePower: (map['pickle_power_count'] as num).toInt(),
        if (((map['same_count'] as num?)?.toInt() ?? 0) > 0)
          ReactionType.same: (map['same_count'] as num).toInt(),
        if (((map['haha_count'] as num?)?.toInt() ?? 0) > 0)
          ReactionType.haha: (map['haha_count'] as num).toInt(),
        if (((map['paddle_down_count'] as num?)?.toInt() ?? 0) > 0)
          ReactionType.paddleDown: (map['paddle_down_count'] as num).toInt(),
      };
    }

    // Extract author profile if joined via PostgREST `profiles(...)`
    final joinedProfile = map['profiles'] is Map
        ? Map<String, dynamic>.from(map['profiles'] as Map)
        : null;

    final rawIsAnon = map['is_anonymous'];
    final isAnon = rawIsAnon == true || (rawIsAnon is num && rawIsAnon == 1);

    final rawFlagged = map['flagged_off_topic'];
    final isFlagged = rawFlagged == true || (rawFlagged is num && rawFlagged == 1);

    final rawBookmarked = map['is_bookmarked'];
    final isBm = bookmarked ??
        (rawBookmarked == true || (rawBookmarked is num && rawBookmarked.toInt() > 0));

    final resolvedComments = comments ?? (map['comment_count'] as num?)?.toInt() ?? 0;

    final resolvedUserReaction = userReaction ??
        (map['user_reaction'] != null
            ? ReactionType.fromMap(map['user_reaction'] as String)
            : null);

    final resolvedAuthorUsername = authorName ??
        (map['author_username'] as String?) ??
        (joinedProfile?['username'] as String?);

    final resolvedAuthorAvatar = authorAvatar ??
        (map['author_avatar_url'] as String?) ??
        (map['author_avatar'] as String?) ??
        (joinedProfile?['avatar_url'] as String?);

    final rawRole = map['author_role'] ?? joinedProfile?['role'];
    final resolvedAuthorRole =
        role ?? (rawRole != null ? UserRole.fromMap(rawRole as String) : null);

    return RantModel(
      id: map['id'] as String,
      // `author_id` is NULL in `rants_public` when `is_anonymous` is true for normal users
      authorId: (map['author_id'] as String?) ?? '',
      title: map['title'] as String,
      body: map['body'] as String,
      moodTag: MoodTag.fromMap(map['mood_tag'] as String?),
      category: RantCategory.fromMap(map['category'] as String?),
      intensity: (map['intensity'] as num?)?.toInt() ?? 3,
      courtName: map['court_name'] as String?,
      imagePath: (map['image_url'] ?? map['image_path']) as String?,
      isAnonymous: isAnon,
      status: RantStatus.fromMap(map['status'] as String?),
      flaggedOffTopic: isFlagged,
      removalReason: map['removal_reason'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse((map['updated_at'] ?? map['created_at']) as String),
      authorUsername: resolvedAuthorUsername,
      authorAvatarPath: resolvedAuthorAvatar,
      authorRole: resolvedAuthorRole,
      reactionCounts: resolvedReactions,
      userReaction: resolvedUserReaction,
      commentCount: resolvedComments,
      isBookmarked: isBm,
    );
  }
}
