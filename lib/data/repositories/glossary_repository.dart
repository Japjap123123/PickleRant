import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';

abstract class GlossaryRepository {
  Future<List<GlossaryTermModel>> getAllTerms();
  Future<List<GlossaryTermModel>> searchTerms(String query);
  Future<void> insertTerm(GlossaryTermModel term);
}

class SupabaseGlossaryRepository implements GlossaryRepository {
  final SupabaseClient? _client;

  SupabaseGlossaryRepository({SupabaseClient? client}) : _client = _resolveClient(client);

  static SupabaseClient? _resolveClient(SupabaseClient? client) => client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  @override
  Future<List<GlossaryTermModel>> getAllTerms() async {
    final rows = await _supabase
        .from('glossary_terms')
        .select()
        .order('term', ascending: true);

    return (rows as List<dynamic>)
        .map((r) => GlossaryTermModel.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  @override
  Future<List<GlossaryTermModel>> searchTerms(String query) async {
    final clean = query.trim().replaceAll(',', ' ');
    if (clean.isEmpty) {
      return await getAllTerms();
    }

    final rows = await _supabase
        .from('glossary_terms')
        .select()
        .or('term.ilike.%$clean%,definition.ilike.%$clean%')
        .order('term', ascending: true);

    return (rows as List<dynamic>)
        .map((r) => GlossaryTermModel.fromMap(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  @override
  Future<void> insertTerm(GlossaryTermModel term) async {
    await _supabase.from('glossary_terms').upsert({
      'id': term.id,
      'term': term.term,
      'definition': term.definition,
    });
  }
}
