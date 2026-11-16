class BookmarkModel {
  final String userId;
  final String rantId;
  final DateTime createdAt;

  const BookmarkModel({
    required this.userId,
    required this.rantId,
    required this.createdAt,
  });

  BookmarkModel copyWith({
    String? userId,
    String? rantId,
    DateTime? createdAt,
  }) {
    return BookmarkModel(
      userId: userId ?? this.userId,
      rantId: rantId ?? this.rantId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'user_id': userId,
      'rant_id': rantId,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory BookmarkModel.fromMap(Map<String, dynamic> map) {
    return BookmarkModel(
      userId: map['user_id'] as String,
      rantId: map['rant_id'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
