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

  factory RantModel.fromMap(Map<String, dynamic> map, {
    Map<ReactionType, int> reactions = const {},
    ReactionType? userReaction,
    int comments = 0,
    bool bookmarked = false,
    String? authorName,
    String? authorAvatar,
    UserRole? role,
  }) {
    return RantModel(
      id: map['id'] as String,
      authorId: map['author_id'] as String,
      title: map['title'] as String,
      body: map['body'] as String,
      moodTag: MoodTag.fromMap(map['mood_tag'] as String?),
      category: RantCategory.fromMap(map['category'] as String?),
      intensity: (map['intensity'] as num?)?.toInt() ?? 3,
      courtName: map['court_name'] as String?,
      imagePath: map['image_path'] as String?,
      isAnonymous: (map['is_anonymous'] as num?) == 1,
      status: RantStatus.fromMap(map['status'] as String?),
      flaggedOffTopic: (map['flagged_off_topic'] as num?) == 1,
      removalReason: map['removal_reason'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
      authorUsername: authorName ?? map['author_username'] as String?,
      authorAvatarPath: authorAvatar ?? map['author_avatar'] as String?,
      authorRole: role ?? (map['author_role'] != null ? UserRole.fromMap(map['author_role'] as String) : null),
      reactionCounts: reactions,
      userReaction: userReaction,
      commentCount: comments,
      isBookmarked: bookmarked,
    );
  }
}
