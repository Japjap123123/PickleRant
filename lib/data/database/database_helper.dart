import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DatabaseHelper {
  static const String _dbName = 'picklerant.db';
  static const int _dbVersion = 1;

  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);

    return await openDatabase(
      path,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON;');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.transaction((txn) async {
      // 1. Users table
      await txn.execute('''
        CREATE TABLE users (
          id TEXT PRIMARY KEY,
          username TEXT UNIQUE NOT NULL,
          email TEXT UNIQUE NOT NULL,
          password_hash TEXT NOT NULL,
          salt TEXT NOT NULL,
          role TEXT NOT NULL DEFAULT 'user',
          avatar_path TEXT,
          bio TEXT,
          skill_level TEXT NOT NULL DEFAULT 'Intermediate',
          favorite_paddle TEXT,
          home_court TEXT,
          strikes INTEGER NOT NULL DEFAULT 0,
          status TEXT NOT NULL DEFAULT 'active',
          suspended_until TEXT,
          approved_rant_count INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL
        );
      ''');

      // 2. Rants table
      await txn.execute('''
        CREATE TABLE rants (
          id TEXT PRIMARY KEY,
          author_id TEXT NOT NULL,
          title TEXT NOT NULL,
          body TEXT NOT NULL,
          mood_tag TEXT NOT NULL,
          category TEXT NOT NULL,
          intensity INTEGER NOT NULL DEFAULT 3,
          court_name TEXT,
          image_path TEXT,
          is_anonymous INTEGER NOT NULL DEFAULT 0,
          status TEXT NOT NULL DEFAULT 'pending',
          flagged_off_topic INTEGER NOT NULL DEFAULT 0,
          removal_reason TEXT,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          FOREIGN KEY (author_id) REFERENCES users(id) ON DELETE CASCADE
        );
      ''');

      // 3. Comments table
      await txn.execute('''
        CREATE TABLE comments (
          id TEXT PRIMARY KEY,
          rant_id TEXT NOT NULL,
          author_id TEXT NOT NULL,
          parent_comment_id TEXT,
          body TEXT NOT NULL,
          status TEXT NOT NULL DEFAULT 'visible',
          created_at TEXT NOT NULL,
          FOREIGN KEY (rant_id) REFERENCES rants(id) ON DELETE CASCADE,
          FOREIGN KEY (author_id) REFERENCES users(id) ON DELETE CASCADE,
          FOREIGN KEY (parent_comment_id) REFERENCES comments(id) ON DELETE CASCADE
        );
      ''');

      // 4. Reactions table
      await txn.execute('''
        CREATE TABLE reactions (
          id TEXT PRIMARY KEY,
          rant_id TEXT NOT NULL,
          user_id TEXT NOT NULL,
          type TEXT NOT NULL,
          created_at TEXT NOT NULL,
          UNIQUE(rant_id, user_id),
          FOREIGN KEY (rant_id) REFERENCES rants(id) ON DELETE CASCADE,
          FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        );
      ''');

      // 5. Bookmarks table
      await txn.execute('''
        CREATE TABLE bookmarks (
          user_id TEXT NOT NULL,
          rant_id TEXT NOT NULL,
          created_at TEXT NOT NULL,
          PRIMARY KEY (user_id, rant_id),
          FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
          FOREIGN KEY (rant_id) REFERENCES rants(id) ON DELETE CASCADE
        );
      ''');

      // 6. Reports table
      await txn.execute('''
        CREATE TABLE reports (
          id TEXT PRIMARY KEY,
          reporter_id TEXT NOT NULL,
          target_type TEXT NOT NULL,
          target_id TEXT NOT NULL,
          reason TEXT NOT NULL,
          note TEXT,
          status TEXT NOT NULL DEFAULT 'open',
          created_at TEXT NOT NULL,
          UNIQUE(reporter_id, target_type, target_id),
          FOREIGN KEY (reporter_id) REFERENCES users(id) ON DELETE CASCADE
        );
      ''');

      // 7. Moderation logs table
      await txn.execute('''
        CREATE TABLE moderation_logs (
          id TEXT PRIMARY KEY,
          moderator_id TEXT NOT NULL,
          action TEXT NOT NULL,
          target_user_id TEXT NOT NULL,
          target_type TEXT,
          target_id TEXT,
          reason TEXT,
          created_at TEXT NOT NULL,
          FOREIGN KEY (moderator_id) REFERENCES users(id) ON DELETE CASCADE,
          FOREIGN KEY (target_user_id) REFERENCES users(id) ON DELETE CASCADE
        );
      ''');

      // 8. Notifications table
      await txn.execute('''
        CREATE TABLE notifications (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          type TEXT NOT NULL,
          message TEXT NOT NULL,
          related_rant_id TEXT,
          is_read INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL,
          FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        );
      ''');

      // 9. Glossary terms table
      await txn.execute('''
        CREATE TABLE glossary_terms (
          id TEXT PRIMARY KEY,
          term TEXT NOT NULL,
          definition TEXT NOT NULL
        );
      ''');

      // Indexes for performance
      await txn.execute('CREATE INDEX idx_users_username ON users(username);');
      await txn.execute('CREATE INDEX idx_users_email ON users(email);');
      await txn.execute('CREATE INDEX idx_users_status ON users(status);');

      await txn.execute('CREATE INDEX idx_rants_status ON rants(status);');
      await txn.execute('CREATE INDEX idx_rants_created_at ON rants(created_at);');
      await txn.execute('CREATE INDEX idx_rants_author_id ON rants(author_id);');
      await txn.execute('CREATE INDEX idx_rants_mood_tag ON rants(mood_tag);');
      await txn.execute('CREATE INDEX idx_rants_category ON rants(category);');
      await txn.execute('CREATE INDEX idx_rants_court_name ON rants(court_name);');

      await txn.execute('CREATE INDEX idx_comments_rant_id ON comments(rant_id);');
      await txn.execute('CREATE INDEX idx_comments_author_id ON comments(author_id);');
      await txn.execute('CREATE INDEX idx_comments_parent ON comments(parent_comment_id);');

      await txn.execute('CREATE INDEX idx_reactions_rant_id ON reactions(rant_id);');
      await txn.execute('CREATE INDEX idx_bookmarks_user_id ON bookmarks(user_id);');

      await txn.execute('CREATE INDEX idx_reports_status ON reports(status);');
      await txn.execute('CREATE INDEX idx_reports_target ON reports(target_type, target_id);');

      await txn.execute('CREATE INDEX idx_logs_created_at ON moderation_logs(created_at);');
      await txn.execute('CREATE INDEX idx_notifs_user_read ON notifications(user_id, is_read);');
    });
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Migration handling for future versions
  }

  /// Closes database connection
  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  /// Wipes all tables for testing or demo reset
  Future<void> clearAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('notifications');
      await txn.delete('moderation_logs');
      await txn.delete('reports');
      await txn.delete('bookmarks');
      await txn.delete('reactions');
      await txn.delete('comments');
      await txn.delete('rants');
      await txn.delete('glossary_terms');
      await txn.delete('users');
    });
  }
}
