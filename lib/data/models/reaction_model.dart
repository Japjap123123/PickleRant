import 'enums.dart';

class ReactionModel {
  final String id;
  final String rantId;
  final String userId;
  final ReactionType type;
  final DateTime createdAt;

  const ReactionModel({
    required this.id,
    required this.rantId,
    required this.userId,
    required this.type,
    required this.createdAt,
  });

  ReactionModel copyWith({
    String? id,
    String? rantId,
    String? userId,
    ReactionType? type,
    DateTime? createdAt,
  }) {
    return ReactionModel(
      id: id ?? this.id,
      rantId: rantId ?? this.rantId,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'rant_id': rantId,
      'user_id': userId,
      'type': type.toMap(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ReactionModel.fromMap(Map<String, dynamic> map) {
    return ReactionModel(
      id: map['id'] as String,
      rantId: map['rant_id'] as String,
      userId: map['user_id'] as String,
      type: ReactionType.fromMap(map['type'] as String?),
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
