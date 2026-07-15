import 'dart:convert';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../../domain/models/statement.dart';
import '../../domain/models/transaction.dart';
import '../banks/indian_bank_registry.dart';
import 'backup_excluder.dart';
import 'statement_repository.dart';

class LocalStatementRepository implements StatementRepository {
  LocalStatementRepository({DatabaseFactory? factory, String? databasePath})
    : this._(factory ?? databaseFactory, databasePath);

  LocalStatementRepository._(this._factory, this._databasePath);

  final DatabaseFactory _factory;
  final String? _databasePath;
  Database? _database;
  Future<Database>? _openingDatabase;

  Future<Database> get _db async {
    final existing = _database;
    if (existing != null) return existing;
    final opening = _openingDatabase;
    if (opening != null) return opening;

    final future = _openDatabase();
    _openingDatabase = future;
    try {
      final database = await future;
      _database = database;
      return database;
    } finally {
      _openingDatabase = null;
    }
  }

  Future<Database> _openDatabase() async {
    final resolvedPath =
        _databasePath ??
        path.join(await getDatabasesPath(), 'spend_lens.sqlite');
    final database = await _factory.openDatabase(
      resolvedPath,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE statements (
              id TEXT PRIMARY KEY,
              imported_at INTEGER NOT NULL,
              bank_name TEXT,
              file_name TEXT NOT NULL,
              analysis_json TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE merchant_rules (
              merchant_key TEXT PRIMARY KEY,
              category TEXT NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE settings (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
        },
      ),
    );
    await NativeBackupExcluder.excludeDatabasePath(resolvedPath);
    return database;
  }

  @override
  Future<List<StatementAnalysis>> loadStatements() async {
    final db = await _db;
    final rows = await db.query(
      'statements',
      columns: ['analysis_json'],
      orderBy: 'imported_at DESC',
    );
    return rows
        .map((row) {
          final decoded =
              jsonDecode(row['analysis_json']! as String)
                  as Map<String, Object?>;
          return StatementAnalysis.fromJson(
            decoded,
            bankById: IndianBankRegistry.byId,
          );
        })
        .toList(growable: false);
  }

  @override
  Future<void> saveStatement(StatementAnalysis statement) async {
    final db = await _db;
    await db.insert(
      'statements',
      _statementValues(statement),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> saveCategoryChanges({
    required List<StatementAnalysis> statements,
    String? normalizedMerchant,
    SpendCategory? merchantCategory,
  }) async {
    final db = await _db;
    await db.transaction((transaction) async {
      for (final statement in statements) {
        await transaction.insert(
          'statements',
          _statementValues(statement),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      if (normalizedMerchant != null && merchantCategory != null) {
        await transaction.insert('merchant_rules', {
          'merchant_key': normalizedMerchant,
          'category': merchantCategory.name,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  @override
  Future<void> deleteStatement(String statementId) async {
    final db = await _db;
    await db.delete('statements', where: 'id = ?', whereArgs: [statementId]);
  }

  @override
  Future<void> clearStatements() async {
    final db = await _db;
    await db.delete('statements');
  }

  @override
  Future<void> clearAllFinancialData() async {
    final db = await _db;
    await db.transaction((transaction) async {
      await transaction.delete('statements');
      await transaction.delete('merchant_rules');
    });
  }

  @override
  Future<Map<String, SpendCategory>> loadMerchantRules() async {
    final db = await _db;
    final rows = await db.query('merchant_rules');
    return {
      for (final row in rows)
        row['merchant_key']! as String: SpendCategory.values.byName(
          row['category']! as String,
        ),
    };
  }

  @override
  Future<void> saveMerchantRule(
    String normalizedMerchant,
    SpendCategory category,
  ) async {
    final db = await _db;
    await db.insert('merchant_rules', {
      'merchant_key': normalizedMerchant,
      'category': category.name,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> deleteMerchantRule(String normalizedMerchant) async {
    final db = await _db;
    await db.delete(
      'merchant_rules',
      where: 'merchant_key = ?',
      whereArgs: [normalizedMerchant],
    );
  }

  @override
  Future<String?> readSetting(String key) async {
    final db = await _db;
    final rows = await db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value']! as String;
  }

  @override
  Future<void> writeSetting(String key, String value) async {
    final db = await _db;
    await db.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> close() async {
    final database = _database;
    _database = null;
    _openingDatabase = null;
    await database?.close();
  }

  Map<String, Object?> _statementValues(StatementAnalysis statement) => {
    'id': statement.id,
    'imported_at': statement.importedAt.millisecondsSinceEpoch,
    'bank_name': statement.bank?.name,
    'file_name': statement.fileName,
    'analysis_json': jsonEncode(statement.toJson()),
  };
}
