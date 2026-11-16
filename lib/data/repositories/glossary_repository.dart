import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/models.dart';

abstract class GlossaryRepository {
  Future<List<GlossaryTermModel>> getAllTerms();
  Future<List<GlossaryTermModel>> searchTerms(String query);
  Future<void> insertTerm(GlossaryTermModel term, {Transaction? txn});
}

class SqliteGlossaryRepository implements GlossaryRepository {
  final DatabaseHelper _dbHelper;

  SqliteGlossaryRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  @override
  Future<List<GlossaryTermModel>> getAllTerms() async {
    final db = await _dbHelper.database;
    final rows = await db.query('glossary_terms', orderBy: 'term ASC');
    return rows.map((r) => GlossaryTermModel.fromMap(r)).toList();
  }

  @override
  Future<List<GlossaryTermModel>> searchTerms(String query) async {
    final db = await _dbHelper.database;
    final term = '%${query.trim()}%';
    final rows = await db.query(
      'glossary_terms',
      where: 'term LIKE ? OR definition LIKE ?',
      whereArgs: [term, term],
      orderBy: 'term ASC',
    );
    return rows.map((r) => GlossaryTermModel.fromMap(r)).toList();
  }

  @override
  Future<void> insertTerm(GlossaryTermModel term, {Transaction? txn}) async {
    final executor = txn ?? await _dbHelper.database;
    await executor.insert('glossary_terms', term.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
