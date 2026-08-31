import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';

const sezaOsSecureStorage = FlutterSecureStorage(
  aOptions: AndroidOptions(
    sharedPreferencesName: 'sezaos_secure_storage_v2',
    preferencesKeyPrefix: 'sezaos_v2_',
    resetOnError: false,
    migrateOnAlgorithmChange: false,
  ),
);

enum JournalPaymentState {
  created,
  submitted,
  approved,
  synced,
  failed,
  cancelled,
}

bool isJournalTransitionAllowed(
  JournalPaymentState? previous,
  JournalPaymentState next,
) {
  final allowed = switch (previous) {
    null => const {JournalPaymentState.created},
    JournalPaymentState.created => const {
      JournalPaymentState.submitted,
      JournalPaymentState.failed,
      JournalPaymentState.cancelled,
    },
    JournalPaymentState.submitted => const {
      JournalPaymentState.approved,
      JournalPaymentState.failed,
      JournalPaymentState.cancelled,
    },
    JournalPaymentState.approved => const {JournalPaymentState.synced},
    JournalPaymentState.synced ||
    JournalPaymentState.failed ||
    JournalPaymentState.cancelled => const <JournalPaymentState>{},
  };
  return allowed.contains(next);
}

class DiagnosticRecord {
  const DiagnosticRecord({
    required this.occurredAt,
    required this.level,
    required this.event,
    required this.supportCode,
    required this.details,
  });

  final DateTime occurredAt;
  final String level;
  final String event;
  final String? supportCode;
  final Map<String, Object?> details;
}

class JournalOutboxRecord {
  const JournalOutboxRecord({
    required this.sequence,
    required this.transactionId,
    required this.idempotencyKey,
    required this.state,
    required this.amountMinor,
    required this.currency,
    required this.occurredAt,
    required this.details,
    required this.entryHash,
    required this.attempts,
    this.providerReference,
    this.previousHash,
  });

  final int sequence;
  final String transactionId;
  final String idempotencyKey;
  final JournalPaymentState state;
  final int amountMinor;
  final String currency;
  final String? providerReference;
  final DateTime occurredAt;
  final Map<String, Object?> details;
  final String? previousHash;
  final String entryHash;
  final int attempts;

  Map<String, Object?> toWire() => {
    'sequence': sequence,
    'transactionId': transactionId,
    'idempotencyKey': idempotencyKey,
    'state': state.name,
    'amountMinor': amountMinor,
    'currency': currency,
    'providerReference': providerReference,
    'occurredAt': occurredAt.toUtc().toIso8601String(),
    'details': details,
    'previousHash': previousHash,
    'entryHash': entryHash,
  };
}

class JournalOutboxStats {
  const JournalOutboxStats({
    required this.pending,
    required this.failedAttempts,
    this.lastSyncedAt,
  });

  final int pending;
  final int failedAttempts;
  final DateTime? lastSyncedAt;
}

class EncryptedJournal {
  EncryptedJournal({FlutterSecureStorage? secureStorage, String? databasePath})
    : _secureStorage = secureStorage ?? sezaOsSecureStorage,
      _databasePathOverride = databasePath;

  static const _keyName = 'journal-key';
  static const _databaseName = 'sezaos-merchant-journal-v2.db';

  final FlutterSecureStorage _secureStorage;
  final String? _databasePathOverride;
  Database? _database;

  bool get isOpen => _database != null;

  Database get _db {
    final database = _database;
    if (database == null) {
      throw StateError('Encrypted SezaOS journal is not open');
    }
    return database;
  }

  Future<void> initialize() async {
    if (_database != null) return;

    var password = await _secureStorage.read(key: _keyName);
    if (password == null || password.isEmpty) {
      final random = Random.secure();
      password = base64UrlEncode(
        List<int>.generate(32, (_) => random.nextInt(256)),
      );
      await _secureStorage.write(key: _keyName, value: password);
    }

    final databasePath =
        _databasePathOverride ??
        p.join(await getDatabasesPath(), _databaseName);
    _database = await openDatabase(
      databasePath,
      password: password,
      version: 2,
      onConfigure: (database) async {
        await database.execute('PRAGMA foreign_keys = ON');
        await _configureSecureDelete(database);
      },
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE journal_events (
            sequence INTEGER PRIMARY KEY AUTOINCREMENT,
            transaction_id TEXT NOT NULL,
            idempotency_key TEXT NOT NULL,
            state TEXT NOT NULL,
            amount_minor INTEGER NOT NULL CHECK (amount_minor > 0),
            currency TEXT NOT NULL,
            provider_reference TEXT,
            occurred_at TEXT NOT NULL,
            details_json TEXT NOT NULL DEFAULT '{}',
            previous_hash TEXT,
            entry_hash TEXT NOT NULL UNIQUE,
            outbox_synced_at TEXT,
            outbox_attempts INTEGER NOT NULL DEFAULT 0,
            outbox_last_error TEXT
          )
        ''');
        await database.execute(
          'CREATE INDEX idx_journal_transaction '
          'ON journal_events(transaction_id, sequence)',
        );
        await database.execute(
          'CREATE UNIQUE INDEX idx_journal_transition '
          'ON journal_events(transaction_id, state)',
        );
        await database.execute(
          'CREATE INDEX idx_journal_outbox '
          'ON journal_events(outbox_synced_at, sequence)',
        );
        await database.execute('''
          CREATE TABLE diagnostic_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            occurred_at TEXT NOT NULL,
            level TEXT NOT NULL,
            event TEXT NOT NULL,
            support_code TEXT,
            details_json TEXT NOT NULL DEFAULT '{}'
          )
        ''');
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await database.execute(
            'ALTER TABLE journal_events ADD COLUMN outbox_synced_at TEXT',
          );
          await database.execute(
            'ALTER TABLE journal_events ADD COLUMN '
            'outbox_attempts INTEGER NOT NULL DEFAULT 0',
          );
          await database.execute(
            'ALTER TABLE journal_events ADD COLUMN outbox_last_error TEXT',
          );
          await database.execute(
            'CREATE INDEX IF NOT EXISTS idx_journal_outbox '
            'ON journal_events(outbox_synced_at, sequence)',
          );
        }
      },
    );
  }

  static Future<void> _configureSecureDelete(Database database) async {
    try {
      await database.rawQuery('PRAGMA secure_delete = ON');
      final rows = await database.rawQuery('PRAGMA secure_delete');
      final value = rows.isEmpty || rows.first.isEmpty
          ? 'unknown'
          : rows.first.values.first;
      if (kDebugMode) {
        debugPrint('SezaOS journal: PRAGMA secure_delete=$value');
      }
    } catch (error, stackTrace) {
      // This is defense in depth. SQLCipher keying and opening the journal
      // remain authoritative, so an optional PRAGMA must never block startup.
      if (kDebugMode) {
        debugPrint(
          'SezaOS journal: optional secure_delete unavailable: $error',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  Future<bool> encryptionKeyAvailable() async {
    try {
      final value = await _secureStorage.read(key: _keyName);
      return value != null && value.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<void> appendPaymentTransition({
    required String transactionId,
    required String idempotencyKey,
    required JournalPaymentState state,
    required int amountMinor,
    String currency = 'HTG',
    String? providerReference,
    DateTime? occurredAt,
    Map<String, Object?> details = const {},
  }) async {
    if (amountMinor <= 0) {
      throw const FormatException('Payment amount must be greater than zero');
    }
    final at = (occurredAt ?? DateTime.now()).toUtc();
    await _db.transaction((transaction) async {
      final previousForPayment = await transaction.query(
        'journal_events',
        columns: ['state'],
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
        orderBy: 'sequence DESC',
        limit: 1,
      );
      final previousState = previousForPayment.isEmpty
          ? null
          : JournalPaymentState.values.byName(
              previousForPayment.first['state']! as String,
            );
      _validateTransition(previousState, state);

      final previousRows = await transaction.query(
        'journal_events',
        columns: ['entry_hash'],
        orderBy: 'sequence DESC',
        limit: 1,
      );
      final previousHash = previousRows.isEmpty
          ? null
          : previousRows.first['entry_hash']! as String;
      final detailsJson = jsonEncode(details);
      final entryHash = sha256
          .convert(
            utf8.encode(
              [
                previousHash ?? '',
                transactionId,
                idempotencyKey,
                state.name,
                amountMinor,
                currency,
                providerReference ?? '',
                at.toIso8601String(),
                detailsJson,
              ].join('|'),
            ),
          )
          .toString();
      await transaction.insert('journal_events', {
        'transaction_id': transactionId,
        'idempotency_key': idempotencyKey,
        'state': state.name,
        'amount_minor': amountMinor,
        'currency': currency,
        'provider_reference': providerReference,
        'occurred_at': at.toIso8601String(),
        'details_json': detailsJson,
        'previous_hash': previousHash,
        'entry_hash': entryHash,
      });
    });
  }

  static void _validateTransition(
    JournalPaymentState? previous,
    JournalPaymentState next,
  ) {
    if (!isJournalTransitionAllowed(previous, next)) {
      throw StateError(
        'Invalid journal transition ${previous?.name ?? 'none'} -> '
        '${next.name}',
      );
    }
  }

  Future<void> appendDiagnostic(
    String event, {
    String level = 'INFO',
    String? supportCode,
    Map<String, Object?> details = const {},
  }) async {
    await _db.insert('diagnostic_logs', {
      'occurred_at': DateTime.now().toUtc().toIso8601String(),
      'level': level,
      'event': event,
      'support_code': supportCode,
      'details_json': jsonEncode(details),
    });
  }

  Future<List<JournalOutboxRecord>> pendingOutbox({int limit = 100}) async {
    final safeLimit = limit.clamp(1, 200).toInt();
    final rows = await _db.query(
      'journal_events',
      where: 'outbox_synced_at IS NULL',
      orderBy: 'sequence ASC',
      limit: safeLimit,
    );
    return rows.map(_outboxRecordFromRow).toList(growable: false);
  }

  Future<void> markOutboxSynced(
    Iterable<String> entryHashes, {
    DateTime? syncedAt,
  }) async {
    final hashes = entryHashes
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (hashes.isEmpty) return;
    final placeholders = List.filled(hashes.length, '?').join(',');
    await _db.rawUpdate(
      'UPDATE journal_events '
      'SET outbox_synced_at = ?, outbox_last_error = NULL '
      'WHERE entry_hash IN ($placeholders)',
      [(syncedAt ?? DateTime.now()).toUtc().toIso8601String(), ...hashes],
    );
  }

  Future<void> markOutboxFailed(
    Iterable<String> entryHashes,
    String error,
  ) async {
    final hashes = entryHashes
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (hashes.isEmpty) return;
    final placeholders = List.filled(hashes.length, '?').join(',');
    await _db.rawUpdate(
      'UPDATE journal_events '
      'SET outbox_attempts = outbox_attempts + 1, outbox_last_error = ? '
      'WHERE outbox_synced_at IS NULL AND entry_hash IN ($placeholders)',
      [error.length > 240 ? error.substring(0, 240) : error, ...hashes],
    );
  }

  Future<JournalOutboxStats> outboxStats() async {
    final rows = await _db.rawQuery(
      'SELECT COALESCE(SUM(CASE WHEN outbox_synced_at IS NULL '
      'THEN 1 ELSE 0 END), 0) AS pending, '
      'COALESCE(SUM(outbox_attempts), 0) AS failed_attempts, '
      'MAX(outbox_synced_at) AS last_synced_at '
      'FROM journal_events',
    );
    final row = rows.first;
    final rawLast = row['last_synced_at'] as String?;
    return JournalOutboxStats(
      pending: (row['pending'] as num?)?.toInt() ?? 0,
      failedAttempts: (row['failed_attempts'] as num?)?.toInt() ?? 0,
      lastSyncedAt: rawLast == null ? null : DateTime.tryParse(rawLast),
    );
  }

  Future<List<DiagnosticRecord>> recentDiagnostics({int limit = 100}) async {
    final rows = await _db.query(
      'diagnostic_logs',
      orderBy: 'occurred_at DESC',
      limit: limit,
    );
    return rows
        .map(
          (row) => DiagnosticRecord(
            occurredAt: DateTime.parse(row['occurred_at']! as String),
            level: row['level']! as String,
            event: row['event']! as String,
            supportCode: row['support_code'] as String?,
            details: (jsonDecode(row['details_json']! as String) as Map)
                .cast<String, Object?>(),
          ),
        )
        .toList(growable: false);
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  static JournalOutboxRecord _outboxRecordFromRow(Map<String, Object?> row) {
    Map<String, Object?> details = const {};
    try {
      final decoded = jsonDecode(row['details_json']! as String);
      if (decoded is Map) details = decoded.cast<String, Object?>();
    } catch (_) {
      details = const {};
    }
    return JournalOutboxRecord(
      sequence: row['sequence']! as int,
      transactionId: row['transaction_id']! as String,
      idempotencyKey: row['idempotency_key']! as String,
      state: JournalPaymentState.values.byName(row['state']! as String),
      amountMinor: row['amount_minor']! as int,
      currency: row['currency']! as String,
      providerReference: row['provider_reference'] as String?,
      occurredAt: DateTime.parse(row['occurred_at']! as String),
      details: details,
      previousHash: row['previous_hash'] as String?,
      entryHash: row['entry_hash']! as String,
      attempts: (row['outbox_attempts'] as int?) ?? 0,
    );
  }
}
