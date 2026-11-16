class GlossaryTermModel {
  final String id;
  final String term;
  final String definition;

  const GlossaryTermModel({
    required this.id,
    required this.term,
    required this.definition,
  });

  GlossaryTermModel copyWith({
    String? id,
    String? term,
    String? definition,
  }) {
    return GlossaryTermModel(
      id: id ?? this.id,
      term: term ?? this.term,
      definition: definition ?? this.definition,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'term': term,
      'definition': definition,
    };
  }

  factory GlossaryTermModel.fromMap(Map<String, dynamic> map) {
    return GlossaryTermModel(
      id: map['id'] as String,
      term: map['term'] as String,
      definition: map['definition'] as String,
    );
  }
}
