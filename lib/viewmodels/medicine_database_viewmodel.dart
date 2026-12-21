import 'dart:io';

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

class MedicineSuggestion {
  const MedicineSuggestion({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    this.activeIngredient,
    this.manufacturer,
    this.form,
    this.drugClass,
    this.brand,
    this.searchAr,
  });

  final int id;
  final String? nameEn;
  final String? nameAr;
  final String? activeIngredient;
  final String? manufacturer;
  final String? form;
  final String? drugClass;
  final String? brand;
  final String? searchAr;

  String getDisplayName(String languageCode) {
    final preferred = languageCode == 'ar' ? nameAr : nameEn;
    final fallback = languageCode == 'ar' ? nameEn : nameAr;
    return _firstNonEmpty(preferred, fallback, brand) ?? '';
  }

  String? _firstNonEmpty(String? first, String? second, String? third) {
    for (final value in [first, second, third]) {
      if (value?.trim().isNotEmpty == true) {
        return value!.trim();
      }
    }
    return null;
  }
}

class MedicineDatabaseViewModel {
  static const _assetPath = 'assets/db/dawak_medicines.db';
  static const _databaseFileName = 'dawak_medicines.db';

  Database? _databaseInstance;
  Future<Database>? _databaseFuture;

  Future<Database> _database() {
    return _databaseFuture ??= _openDatabase();
  }

  Future<Database> _openDatabase() async {
    final databasesPath = await getDatabasesPath();
    final databasePath = '$databasesPath/$_databaseFileName';
    final databaseFile = File(databasePath);
    if (!await databaseFile.exists()) {
      final asset = await rootBundle.load(_assetPath);
      await databaseFile.parent.create(recursive: true);
      await databaseFile.writeAsBytes(
        asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes),
        flush: true,
      );
    }

    final database = await openDatabase(databasePath, readOnly: true);
    _databaseInstance = database;
    return database;
  }

  Future<List<MedicineSuggestion>> search(String query, {int limit = 7}) async {
    final normalizedQuery = query.trim();
    if (normalizedQuery.isEmpty || limit <= 0) {
      return const [];
    }

    final database = await _database();
    final escapedQuery = _escapeLikeValue(normalizedQuery);
    final prefixPattern = '$escapedQuery%';
    final columns = [
      'id',
      'name_en',
      'name_ar',
      'active_ingredient',
      'manufacturer',
      'form',
      'drug_class',
      'brand',
      'search_ar',
    ].join(', ');

    final prefixRows = await database.rawQuery(
      '''
      SELECT $columns
      FROM medicines
      WHERE name_en COLLATE NOCASE LIKE ? ESCAPE '\\'
         OR name_ar COLLATE NOCASE LIKE ? ESCAPE '\\'
         OR search_ar COLLATE NOCASE LIKE ? ESCAPE '\\'
         OR brand COLLATE NOCASE LIKE ? ESCAPE '\\'
      ORDER BY
        CASE
          WHEN name_en COLLATE NOCASE LIKE ? ESCAPE '\\' THEN 0
          WHEN name_ar COLLATE NOCASE LIKE ? ESCAPE '\\' THEN 0
          WHEN brand COLLATE NOCASE LIKE ? ESCAPE '\\' THEN 0
          ELSE 1
        END,
        length(COALESCE(name_en, name_ar, brand)),
        name_en COLLATE NOCASE
      LIMIT ?
      ''',
      [
        prefixPattern,
        prefixPattern,
        prefixPattern,
        prefixPattern,
        prefixPattern,
        prefixPattern,
        prefixPattern,
        limit,
      ],
    );

    final rows = <Map<String, Object?>>[...prefixRows];
    if (rows.length < limit) {
      final remaining = limit - rows.length;
      final ids = rows.map((row) => row['id']).toList();
      final exclusion = ids.isEmpty
          ? ''
          : 'AND id NOT IN (${List.filled(ids.length, '?').join(', ')})';
      final containsPattern = '%$escapedQuery%';
      final containsRows = await database.rawQuery(
        '''
        SELECT $columns
        FROM medicines
        WHERE (
          name_en COLLATE NOCASE LIKE ? ESCAPE '\\'
          OR name_ar COLLATE NOCASE LIKE ? ESCAPE '\\'
          OR search_ar COLLATE NOCASE LIKE ? ESCAPE '\\'
          OR brand COLLATE NOCASE LIKE ? ESCAPE '\\'
        )
        $exclusion
        ORDER BY
          CASE
            WHEN name_en COLLATE NOCASE LIKE ? ESCAPE '\\' THEN 0
            WHEN name_ar COLLATE NOCASE LIKE ? ESCAPE '\\' THEN 0
            WHEN brand COLLATE NOCASE LIKE ? ESCAPE '\\' THEN 0
            ELSE 1
          END,
          length(COALESCE(name_en, name_ar, brand)),
          name_en COLLATE NOCASE
        LIMIT ?
        ''',
        [
          containsPattern,
          containsPattern,
          containsPattern,
          containsPattern,
          ...ids,
          containsPattern,
          containsPattern,
          containsPattern,
          remaining,
        ],
      );
      rows.addAll(containsRows);
    }

    return rows.map(_suggestionFromRow).toList(growable: false);
  }

  Future<void> close() async {
    final database = _databaseInstance;
    _databaseInstance = null;
    _databaseFuture = null;
    await database?.close();
  }

  MedicineSuggestion _suggestionFromRow(Map<String, Object?> row) {
    return MedicineSuggestion(
      id: (row['id'] as num).toInt(),
      nameEn: _stringValue(row['name_en']),
      nameAr: _stringValue(row['name_ar']),
      activeIngredient: _stringValue(row['active_ingredient']),
      manufacturer: _stringValue(row['manufacturer']),
      form: _stringValue(row['form']),
      drugClass: _stringValue(row['drug_class']),
      brand: _stringValue(row['brand']),
      searchAr: _stringValue(row['search_ar']),
    );
  }

  String _escapeLikeValue(String value) {
    return value
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
  }

  String? _stringValue(Object? value) {
    final string = value?.toString().trim();
    return string?.isEmpty == true ? null : string;
  }

}
