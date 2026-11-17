import 'enums.dart';

class UserModel {
  final String id;
  final String username;
  final String email;
  final UserRole role;
  final String? avatarPath;
  final String? bio;
  final SkillLevel skillLevel;
  final String? favoritePaddle;
  final String? homeCourt;
  final int strikes;
  final UserStatus status;
  final DateTime? suspendedUntil;
  final int approvedRantCount;
  final DateTime createdAt;

  const UserModel({
    required this.id,
    required this.username,
    this.email = '',
    this.role = UserRole.user,
    this.avatarPath,
    this.bio,
    this.skillLevel = SkillLevel.intermediate,
    this.favoritePaddle,
    this.homeCourt,
    this.strikes = 0,
    this.status = UserStatus.active,
    this.suspendedUntil,
    this.approvedRantCount = 0,
    required this.createdAt,
  });

  String? get avatarUrl => avatarPath;

  bool get isModerator => role == UserRole.moderator || role == UserRole.admin;
  bool get isAdmin => role == UserRole.admin;
  bool get isSuspended {
    if (status == UserStatus.suspended) {
      if (suspendedUntil != null && DateTime.now().isAfter(suspendedUntil!)) {
        return false;
      }
      return true;
    }
    return false;
  }

  bool get isBanned => status == UserStatus.banned;
  bool get meetsTrustThreshold => approvedRantCount >= 3;

  UserModel copyWith({
    String? id,
    String? username,
    String? email,
    UserRole? role,
    String? avatarPath,
    String? bio,
    SkillLevel? skillLevel,
    String? favoritePaddle,
    String? homeCourt,
    int? strikes,
    UserStatus? status,
    DateTime? suspendedUntil,
    bool clearSuspendedUntil = false,
    int? approvedRantCount,
    DateTime? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      username: username ?? this.username,
      email: email ?? this.email,
      role: role ?? this.role,
      avatarPath: avatarPath ?? this.avatarPath,
      bio: bio ?? this.bio,
      skillLevel: skillLevel ?? this.skillLevel,
      favoritePaddle: favoritePaddle ?? this.favoritePaddle,
      homeCourt: homeCourt ?? this.homeCourt,
      strikes: strikes ?? this.strikes,
      status: status ?? this.status,
      suspendedUntil: clearSuspendedUntil ? null : (suspendedUntil ?? this.suspendedUntil),
      approvedRantCount: approvedRantCount ?? this.approvedRantCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Supabase `profiles` table representation
  Map<String, dynamic> toProfileMap() {
    return {
      'id': id,
      'username': username,
      'role': role.toMap(),
      'avatar_url': avatarPath,
      'bio': bio,
      'skill_level': skillLevel.toMap(),
      'favorite_paddle': favoritePaddle,
      'home_court': homeCourt,
      'strikes': strikes,
      'status': status.toMap(),
      'suspended_until': suspendedUntil?.toIso8601String(),
      'approved_rant_count': approvedRantCount,
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// Legacy map representation (kept for compatibility until sqflite removal in M8)
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'username': username,
      'email': email,
      'password_hash': '',
      'salt': '',
      'role': role.toMap(),
      'avatar_path': avatarPath,
      'bio': bio,
      'skill_level': skillLevel.toMap(),
      'favorite_paddle': favoritePaddle,
      'home_court': homeCourt,
      'strikes': strikes,
      'status': status.toMap(),
      'suspended_until': suspendedUntil?.toIso8601String(),
      'approved_rant_count': approvedRantCount,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map, {String? emailOverride}) {
    final rawCreatedAt = map['created_at'];
    final parsedCreatedAt = rawCreatedAt is DateTime
        ? rawCreatedAt
        : (rawCreatedAt is String ? DateTime.parse(rawCreatedAt) : DateTime.now());

    final rawSuspended = map['suspended_until'];
    DateTime? parsedSuspended;
    if (rawSuspended is DateTime) {
      parsedSuspended = rawSuspended;
    } else if (rawSuspended is String && rawSuspended.isNotEmpty) {
      parsedSuspended = DateTime.tryParse(rawSuspended);
    }

    return UserModel(
      id: map['id'] as String,
      username: map['username'] as String,
      email: emailOverride ?? (map['email'] as String?) ?? '',
      role: UserRole.fromMap(map['role'] as String?),
      avatarPath: (map['avatar_url'] ?? map['avatar_path']) as String?,
      bio: map['bio'] as String?,
      skillLevel: SkillLevel.fromMap(map['skill_level'] as String?),
      favoritePaddle: map['favorite_paddle'] as String?,
      homeCourt: map['home_court'] as String?,
      strikes: (map['strikes'] as num?)?.toInt() ?? 0,
      status: UserStatus.fromMap(map['status'] as String?),
      suspendedUntil: parsedSuspended,
      approvedRantCount: (map['approved_rant_count'] as num?)?.toInt() ?? 0,
      createdAt: parsedCreatedAt,
    );
  }
}
