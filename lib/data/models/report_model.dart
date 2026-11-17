import 'enums.dart';

class ReportModel {
  final String id;
  final String reporterId;
  final ReportTargetType targetType;
  final String targetId;
  final ReportReason reason;
  final String? note;
  final ReportStatus status;
  final DateTime createdAt;

  // Joined UI fields
  final String? reporterUsername;
  final String? targetSnippet;
  final String? authorId;
  final String? authorUsername;

  const ReportModel({
    required this.id,
    required this.reporterId,
    required this.targetType,
    required this.targetId,
    required this.reason,
    this.note,
    this.status = ReportStatus.open,
    required this.createdAt,
    this.reporterUsername,
    this.targetSnippet,
    this.authorId,
    this.authorUsername,
  });

  bool get isOpen => status == ReportStatus.open;

  ReportModel copyWith({
    String? id,
    String? reporterId,
    ReportTargetType? targetType,
    String? targetId,
    ReportReason? reason,
    String? note,
    ReportStatus? status,
    DateTime? createdAt,
    String? reporterUsername,
    String? targetSnippet,
    String? authorId,
    String? authorUsername,
  }) {
    return ReportModel(
      id: id ?? this.id,
      reporterId: reporterId ?? this.reporterId,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      reason: reason ?? this.reason,
      note: note ?? this.note,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      reporterUsername: reporterUsername ?? this.reporterUsername,
      targetSnippet: targetSnippet ?? this.targetSnippet,
      authorId: authorId ?? this.authorId,
      authorUsername: authorUsername ?? this.authorUsername,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'reporter_id': reporterId,
      'target_type': targetType.toMap(),
      'target_id': targetId,
      'reason': reason.toMap(),
      'note': note,
      'status': status.toMap(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ReportModel.fromMap(
    Map<String, dynamic> map, {
    String? reporterName,
    String? snippet,
    String? targetAuthorId,
    String? targetAuthorName,
  }) {
    final reporterProfile = map['reporter'] is Map
        ? Map<String, dynamic>.from(map['reporter'] as Map)
        : (map['profiles'] is Map ? Map<String, dynamic>.from(map['profiles'] as Map) : null);

    return ReportModel(
      id: map['id'] as String,
      reporterId: map['reporter_id'] as String,
      targetType: ReportTargetType.fromMap(map['target_type'] as String?),
      targetId: map['target_id'] as String,
      reason: ReportReason.fromMap(map['reason'] as String?),
      note: map['note'] as String?,
      status: ReportStatus.fromMap(map['status'] as String?),
      createdAt: DateTime.parse(map['created_at'] as String),
      reporterUsername: reporterName ??
          (map['reporter_username'] as String?) ??
          (reporterProfile?['username'] as String?),
      targetSnippet: snippet ?? map['target_snippet'] as String?,
      authorId: targetAuthorId ?? map['author_id'] as String?,
      authorUsername: targetAuthorName ?? map['author_username'] as String?,
    );
  }
}
