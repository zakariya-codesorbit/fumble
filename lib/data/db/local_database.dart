import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/config/app_config.dart';

/// Local SQLite for connections and the legacy offline fumble queue.
class LocalDatabase {
  LocalDatabase._();
  static final LocalDatabase instance = LocalDatabase._();

  static Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, AppConfig.databaseFileName);

    return openDatabase(
      path,
      version: AppConfig.databaseSchemaVersion,
      onCreate: (db, version) async {
        await _createPendingFumbles(db);
        await _createConnections(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Schema is created complete at v1. Keep column backfill for
        // leftover local DBs from earlier unpublished installs.
        if (oldVersion < 1) {
          await _createPendingFumbles(db);
          await _createConnections(db);
        }
        await _ensureConnectionColumns(db);
      },
      onOpen: (db) async {
        await _ensureConnectionColumns(db);
      },
    );
  }

  static Future<void> _createPendingFumbles(Database db) {
    return db.execute('''
      CREATE TABLE IF NOT EXISTS pending_fumbles (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL UNIQUE,
        created_at INTEGER NOT NULL,
        attempt_count INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL,
        last_error TEXT
      )
    ''');
  }

  static Future<void> _createConnections(Database db) {
    return db.execute('''
      CREATE TABLE IF NOT EXISTS connections (
        owner_uid TEXT NOT NULL,
        peer_uid TEXT NOT NULL,
        name TEXT NOT NULL,
        email TEXT NOT NULL DEFAULT '',
        photo_url TEXT,
        bio TEXT,
        location TEXT,
        phone TEXT,
        whatsapp TEXT,
        share_phone INTEGER NOT NULL DEFAULT 1,
        share_email INTEGER NOT NULL DEFAULT 1,
        share_whatsapp INTEGER NOT NULL DEFAULT 1,
        fumble_lat REAL,
        fumble_lng REAL,
        fumble_place TEXT,
        initiated_by TEXT,
        note TEXT,
        note_updated_at INTEGER,
        ai_image_url TEXT,
        ai_image_storage_path TEXT,
        ai_image_generation_id TEXT,
        ai_image_locked_at INTEGER,
        ai_video_url TEXT,
        ai_video_storage_path TEXT,
        ai_video_generation_id TEXT,
        ai_video_locked_at INTEGER,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        sync_status TEXT NOT NULL,
        PRIMARY KEY (owner_uid, peer_uid)
      )
    ''');
  }

  /// Backfills columns for installs that opened an older schema.
  static Future<void> _ensureConnectionColumns(Database db) async {
    final info = await db.rawQuery('PRAGMA table_info(connections)');
    if (info.isEmpty) return;
    final names = info.map((row) => row['name'] as String).toSet();
    if (!names.contains('fumble_lat')) {
      await db.execute('ALTER TABLE connections ADD COLUMN fumble_lat REAL');
    }
    if (!names.contains('fumble_lng')) {
      await db.execute('ALTER TABLE connections ADD COLUMN fumble_lng REAL');
    }
    if (!names.contains('fumble_place')) {
      await db.execute('ALTER TABLE connections ADD COLUMN fumble_place TEXT');
    }
    if (!names.contains('initiated_by')) {
      await db.execute('ALTER TABLE connections ADD COLUMN initiated_by TEXT');
    }
    if (!names.contains('note')) {
      await db.execute('ALTER TABLE connections ADD COLUMN note TEXT');
    }
    if (!names.contains('note_updated_at')) {
      await db.execute(
        'ALTER TABLE connections ADD COLUMN note_updated_at INTEGER',
      );
    }
    if (!names.contains('location')) {
      await db.execute('ALTER TABLE connections ADD COLUMN location TEXT');
    }
    if (!names.contains('whatsapp')) {
      await db.execute('ALTER TABLE connections ADD COLUMN whatsapp TEXT');
    }
    if (!names.contains('share_whatsapp')) {
      await db.execute(
        'ALTER TABLE connections ADD COLUMN share_whatsapp INTEGER NOT NULL DEFAULT 1',
      );
    }
    // v5: locked AI Image Memory fields (server-authored).
    if (!names.contains('ai_image_url')) {
      await db.execute('ALTER TABLE connections ADD COLUMN ai_image_url TEXT');
    }
    if (!names.contains('ai_image_storage_path')) {
      await db.execute(
        'ALTER TABLE connections ADD COLUMN ai_image_storage_path TEXT',
      );
    }
    if (!names.contains('ai_image_generation_id')) {
      await db.execute(
        'ALTER TABLE connections ADD COLUMN ai_image_generation_id TEXT',
      );
    }
    if (!names.contains('ai_image_locked_at')) {
      await db.execute(
        'ALTER TABLE connections ADD COLUMN ai_image_locked_at INTEGER',
      );
    }
    // Locked AI Video Memory fields (server-authored).
    if (!names.contains('ai_video_url')) {
      await db.execute('ALTER TABLE connections ADD COLUMN ai_video_url TEXT');
    }
    if (!names.contains('ai_video_storage_path')) {
      await db.execute(
        'ALTER TABLE connections ADD COLUMN ai_video_storage_path TEXT',
      );
    }
    if (!names.contains('ai_video_generation_id')) {
      await db.execute(
        'ALTER TABLE connections ADD COLUMN ai_video_generation_id TEXT',
      );
    }
    if (!names.contains('ai_video_locked_at')) {
      await db.execute(
        'ALTER TABLE connections ADD COLUMN ai_video_locked_at INTEGER',
      );
    }
  }

  Future<void> close() async {
    final db = _db;
    if (db != null) {
      await db.close();
      _db = null;
    }
  }
}
