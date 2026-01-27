import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../constants.dart';

/// Database helper for SQLite operations.
class AppDatabase {
  static Database? _database;
  static AppDatabase? _instance;

  AppDatabase._();

  /// Singleton instance
  static AppDatabase get instance {
    _instance ??= AppDatabase._();
    return _instance!;
  }

  /// Get database instance, initializing if needed
  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  /// Initialize the database
  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, AppConstants.databaseName);

    return await openDatabase(
      path,
      version: AppConstants.databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// Create database tables
  Future<void> _onCreate(Database db, int version) async {
    // Vocabulary items table
    await db.execute('''
      CREATE TABLE vocabulary (
        id TEXT PRIMARY KEY,
        word TEXT NOT NULL,
        reading TEXT,
        meaning TEXT NOT NULL,
        example_sentence TEXT,
        language_code TEXT NOT NULL,
        level TEXT DEFAULT 'beginner',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // FSRS card state table
    await db.execute('''
      CREATE TABLE card_state (
        vocabulary_id TEXT PRIMARY KEY,
        due TEXT NOT NULL,
        stability REAL NOT NULL,
        difficulty REAL NOT NULL,
        elapsed_days INTEGER NOT NULL,
        scheduled_days INTEGER NOT NULL,
        reps INTEGER NOT NULL,
        lapses INTEGER NOT NULL,
        state INTEGER NOT NULL,
        last_review TEXT,
        FOREIGN KEY (vocabulary_id) REFERENCES vocabulary(id) ON DELETE CASCADE
      )
    ''');

    // Review history table
    await db.execute('''
      CREATE TABLE review_history (
        id TEXT PRIMARY KEY,
        vocabulary_id TEXT NOT NULL,
        rating INTEGER NOT NULL,
        response_time_ms INTEGER NOT NULL,
        reviewed_at TEXT NOT NULL,
        FOREIGN KEY (vocabulary_id) REFERENCES vocabulary(id) ON DELETE CASCADE
      )
    ''');

    // Learner profile table
    await db.execute('''
      CREATE TABLE learner_profile (
        id TEXT PRIMARY KEY,
        native_language TEXT NOT NULL,
        interests TEXT,
        daily_goal_minutes INTEGER DEFAULT 15,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // Language progress table
    await db.execute('''
      CREATE TABLE language_progress (
        id TEXT PRIMARY KEY,
        learner_id TEXT NOT NULL,
        language_code TEXT NOT NULL,
        language_name TEXT NOT NULL,
        level TEXT DEFAULT 'beginner',
        total_items_learned INTEGER DEFAULT 0,
        current_streak INTEGER DEFAULT 0,
        total_study_time_seconds INTEGER DEFAULT 0,
        last_study_date TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (learner_id) REFERENCES learner_profile(id) ON DELETE CASCADE,
        UNIQUE(learner_id, language_code)
      )
    ''');

    // Study sessions table
    await db.execute('''
      CREATE TABLE study_session (
        id TEXT PRIMARY KEY,
        learner_id TEXT NOT NULL,
        language_code TEXT NOT NULL,
        started_at TEXT NOT NULL,
        ended_at TEXT,
        items_reviewed INTEGER DEFAULT 0,
        correct_count INTEGER DEFAULT 0,
        FOREIGN KEY (learner_id) REFERENCES learner_profile(id) ON DELETE CASCADE
      )
    ''');

    // Create indexes for performance
    await db.execute(
        'CREATE INDEX idx_vocabulary_language ON vocabulary(language_code)');
    await db.execute('CREATE INDEX idx_card_state_due ON card_state(due)');
    await db.execute(
        'CREATE INDEX idx_review_history_vocab ON review_history(vocabulary_id)');
    await db.execute(
        'CREATE INDEX idx_study_session_learner ON study_session(learner_id)');
  }

  /// Handle database upgrades
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Handle migrations here when schema changes
  }

  /// Close database connection
  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  /// Delete database (for testing/reset)
  Future<void> deleteDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, AppConstants.databaseName);
    await databaseFactory.deleteDatabase(path);
    _database = null;
  }
}
