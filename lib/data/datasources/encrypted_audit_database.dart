import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';
import '../../domain/entities/security_models.dart';
import 'secure_vault_datasource.dart';

/// Encrypted SQLCipher local database storing anonymized Trust Score history
/// and Zero-Drift adaptation audit events (no raw content or PII text).
class EncryptedAuditDatabase {
  EncryptedAuditDatabase(this._vault);

  final SecureVaultDatasource _vault;
  Database? _db;

  Future<void> initialize() async {
    if (_db != null) return;
    try {
      final dbPath = await getDatabasesPath();
      final path = p.join(dbPath, 'aegisflow_audit.enc.db');
      final keyHex = await _vault.getOrCreateDatabaseKey();

      _db = await openDatabase(
        path,
        password: keyHex,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE trust_history (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              ts_ms INTEGER NOT NULL,
              label TEXT NOT NULL,
              score REAL NOT NULL,
              tier TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE adaptation_events (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              ts_ms INTEGER NOT NULL,
              accepted INTEGER NOT NULL,
              trust_score REAL NOT NULL,
              reason TEXT NOT NULL
            )
          ''');
        },
      );
    } catch (_) {
      // Gracefully operate in-memory when SQLCipher native lib is unavailable
      // (e.g., unit tests or desktop preview).
      _db = null;
    }
  }

  Future<void> recordTrustPoint(TrustHistoryPoint point, String tier) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.insert('trust_history', {
        'ts_ms': point.timestamp.millisecondsSinceEpoch,
        'label': point.label,
        'score': point.score,
        'tier': tier,
      });
      // Keep database bounded to latest 500 points.
      await db.rawDelete('''
        DELETE FROM trust_history
        WHERE id NOT IN (
          SELECT id FROM trust_history ORDER BY ts_ms DESC LIMIT 500
        )
      ''');
    } catch (_) {
      // Swallow DB errors to avoid blocking pipeline UI.
    }
  }

  Future<void> recordAdaptationEvent({
    required bool accepted,
    required double trustScore,
    required String reason,
  }) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.insert('adaptation_events', {
        'ts_ms': DateTime.now().millisecondsSinceEpoch,
        'accepted': accepted ? 1 : 0,
        'trust_score': trustScore,
        'reason': reason,
      });
    } catch (_) {
      // Swallow DB errors.
    }
  }

  Future<void> purgeAll() async {
    final db = _db;
    if (db == null) return;
    try {
      await db.delete('trust_history');
      await db.delete('adaptation_events');
    } catch (_) {}
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
