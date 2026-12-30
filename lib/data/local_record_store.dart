import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../domain/models.dart';

abstract interface class RecordStore {
  Future<void> initialize();
  Future<WeightEntry?> latestWeight();
  Future<List<WeightEntry>> recentWeights({int limit = 14});
  Future<List<WeightEntry>> allWeights();
  Future<WeightEntry?> weightFor(String date);
  Future<void> saveWeight(WeightEntry entry);
  Future<List<TrainingPlan>> plans();
  Future<List<TrainingPlan>> createPlan(String name);
  Future<List<TrainingPlan>> renamePlan(String id, String name);
  Future<List<TrainingPlan>> activatePlan(String id);
  Future<List<TrainingPlan>> deletePlan(String id);
  Future<List<PlanDay>> planDays(String planId);
  Future<List<DayOverride>> dayOverrides();
  Future<void> savePlanDay(PlanDay day);
  Future<void> savePlanDaysBatch(String planId, List<PlanDay> days);
  Future<void> saveDayOverride(DayOverride day);
  Future<void> clearDayOverride(String date);
  Future<DaySchedule?> scheduleForDate(String planId, String date);
  Future<List<CheckIn>> checkIns();
  Future<void> saveCheckIn(CheckIn entry);
  Future<void> deleteCheckIn(String date);
  Future<List<MealEntry>> mealsForDate(String date);
  Future<List<MealEntry>> allMeals();
  Future<List<MealEntry>> mealsInRange(String startDate, String endDate);
  Future<MealEntry> saveMeal(MealEntry entry);
  Future<List<MealEntry>> saveMealsBatch(List<MealEntry> entries);
  Future<void> deleteMeal(String id);
  Future<void> deleteMealsBatch(List<String> ids);
  Future<List<MealEntry>> frequentFoods({MealType? type, int limit = 6});
  Future<void> replaceAllData({
    required List<TrainingPlan> plans,
    required List<PlanDay> planDays,
    required List<DayOverride> dayOverrides,
    required List<WeightEntry> weights,
    required List<CheckIn> checkIns,
    required List<MealEntry> meals,
  });
  Future<void> close();
}

class LocalRecordStore implements RecordStore {
  LocalRecordStore({
    DatabaseFactory? factory,
    String? databasePath,
    Future<Directory> Function()? documentsDirectory,
  }) : _factory = factory ?? databaseFactory,
       _path = databasePath,
       _documentsDirectory =
           documentsDirectory ?? getApplicationDocumentsDirectory;
  final DatabaseFactory _factory;
  final Future<Directory> Function() _documentsDirectory;
  String? _path;
  Database? _db;
  Directory? mediaDirectory;

  static const schemaVersion = 1;
  static const schema = [
    '''CREATE TABLE exercises (
      id TEXT PRIMARY KEY, body_part_id TEXT NOT NULL,
      name_zh TEXT NOT NULL, name_en TEXT NOT NULL,
      instructions_zh TEXT NOT NULL, instructions_en TEXT NOT NULL
    )''',
    '''CREATE TABLE training_plans (
      id TEXT PRIMARY KEY, name TEXT NOT NULL,
      active INTEGER NOT NULL DEFAULT 0 CHECK(active IN (0,1))
    )''',
    'CREATE UNIQUE INDEX one_active_plan ON training_plans(active) WHERE active = 1',
    '''CREATE TABLE plan_days (
      plan_id TEXT NOT NULL REFERENCES training_plans(id) ON DELETE CASCADE,
      weekday INTEGER NOT NULL CHECK(weekday BETWEEN 1 AND 7),
      kind TEXT NOT NULL CHECK(kind IN ('training','rest')),
      time_slot_id TEXT CHECK(time_slot_id IN ('after_breakfast','before_lunch','after_dinner','before_dinner')),
      body_part_ids TEXT NOT NULL DEFAULT '[]',
      exercise_ids TEXT NOT NULL DEFAULT '[]',
      CHECK((kind='rest' AND time_slot_id IS NULL) OR (kind='training' AND time_slot_id IS NOT NULL)),
      PRIMARY KEY(plan_id,weekday)
    )''',
    '''CREATE TABLE day_overrides (
      local_date TEXT PRIMARY KEY,
      kind TEXT NOT NULL CHECK(kind IN ('training','rest')),
      time_slot_id TEXT CHECK(time_slot_id IN ('after_breakfast','before_lunch','after_dinner','before_dinner')),
      body_part_ids TEXT NOT NULL DEFAULT '[]',
      exercise_ids TEXT NOT NULL DEFAULT '[]',
      CHECK((kind='rest' AND time_slot_id IS NULL) OR (kind='training' AND time_slot_id IS NOT NULL))
    )''',
    '''CREATE TABLE meal_entries (
      id TEXT PRIMARY KEY, local_date TEXT NOT NULL,
      meal_type_id TEXT NOT NULL CHECK(meal_type_id IN ('breakfast','pre_workout','post_workout','other')),
      food_name TEXT NOT NULL, carbs_g REAL NOT NULL CHECK(carbs_g >= 0),
      protein_g REAL NOT NULL CHECK(protein_g >= 0),
      fat_g REAL NOT NULL CHECK(fat_g >= 0), note TEXT NOT NULL DEFAULT ''
    )''',
    'CREATE INDEX meals_by_date ON meal_entries(local_date,meal_type_id)',
    '''CREATE TABLE weight_entries (
      local_date TEXT PRIMARY KEY, kilograms REAL NOT NULL CHECK(kilograms > 0)
    )''',
    '''CREATE TABLE check_ins (
      local_date TEXT PRIMARY KEY,
      kind TEXT NOT NULL CHECK(kind IN ('training','rest')),
      body_part_ids TEXT NOT NULL DEFAULT '[]', completed_at TEXT NOT NULL
    )''',
    '''CREATE TABLE photos (
      id TEXT PRIMARY KEY, meal_entry_id TEXT NOT NULL REFERENCES meal_entries(id) ON DELETE CASCADE,
      relative_path TEXT NOT NULL UNIQUE
    )''',
  ];

  @override
  Future<void> initialize() async {
    if (_db != null) return;
    _path ??= p.join(await _factory.getDatabasesPath(), 'fit_notes.db');
    final db = await _factory.openDatabase(
      _path!,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          for (final statement in schema) {
            await db.execute(statement);
          }
        },
        // Explicitly reject unhandled upgrades; add migrations when schema changes.
        onUpgrade: (db, oldVersion, newVersion) =>
            throw StateError('Missing migration: $oldVersion -> $newVersion'),
      ),
    );
    try {
      mediaDirectory = await Directory(
        p.join((await _documentsDirectory()).path, 'media'),
      ).create(recursive: true);
      _db = db;
    } catch (_) {
      await db.close();
      rethrow;
    }
  }

  Database get _database {
    final db = _db;
    if (db == null) throw StateError('Record store is not initialized');
    return db;
  }

  WeightEntry _weight(Map<String, Object?> row) => WeightEntry(
    date: row['local_date'] as String,
    kilograms: (row['kilograms'] as num).toDouble(),
  );

  @override
  Future<WeightEntry?> latestWeight() async {
    final rows = await _database.query(
      'weight_entries',
      orderBy: 'local_date DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : _weight(rows.single);
  }

  @override
  Future<List<WeightEntry>> recentWeights({int limit = 14}) async {
    final rows = await _database.query(
      'weight_entries',
      orderBy: 'local_date DESC',
      limit: limit,
    );
    return rows.reversed.map(_weight).toList();
  }

  @override
  Future<List<WeightEntry>> allWeights() async {
    final rows = await _database.query(
      'weight_entries',
      orderBy: 'local_date ASC',
    );
    return rows.map(_weight).toList();
  }

  @override
  Future<WeightEntry?> weightFor(String date) async {
    final rows = await _database.query(
      'weight_entries',
      where: 'local_date = ?',
      whereArgs: [date],
    );
    return rows.isEmpty ? null : _weight(rows.single);
  }

  @override
  Future<void> saveWeight(WeightEntry entry) async {
    validatedLocalDate(entry.date);
    validatedWeightKg(entry.kilograms);
    await _database.insert('weight_entries', {
      'local_date': entry.date,
      'kilograms': entry.kilograms,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Scheduled collections will use JSON arrays of stable IDs, never labels.
  static String encodeIds(Iterable<String> ids) => jsonEncode(ids.toList());

  @override
  Future<List<CheckIn>> checkIns() async {
    final rows = await _database.query('check_ins', orderBy: 'local_date');
    return rows
        .map(
          (row) => CheckIn(
            date: row['local_date'] as String,
            kind: DayKind.values.byName(row['kind'] as String),
            bodyParts: List.unmodifiable(
              (jsonDecode(row['body_part_ids'] as String) as List).map(
                (id) => BodyPart.values.singleWhere((part) => part.id == id),
              ),
            ),
            completedAt: DateTime.parse(row['completed_at'] as String),
          ),
        )
        .toList();
  }

  @override
  Future<void> saveCheckIn(CheckIn entry) async {
    validateCheckIn(entry);
    // Insert only: an existing historical snapshot cannot be silently replaced.
    await _database.transaction((txn) async {
      await txn.insert('check_ins', {
        'local_date': entry.date,
        'kind': entry.kind.name,
        'body_part_ids': encodeIds(entry.bodyParts.map((part) => part.id)),
        'completed_at': entry.completedAt.toUtc().toIso8601String(),
      });
    });
  }

  @override
  Future<void> deleteCheckIn(String date) async {
    validatedLocalDate(date);
    await _database.transaction((txn) async {
      await txn.delete('check_ins', where: 'local_date = ?', whereArgs: [date]);
    });
  }

  String _randomId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  MealEntry _meal(Map<String, Object?> row) => MealEntry(
    id: row['id'] as String,
    date: row['local_date'] as String,
    type: MealType.values.singleWhere((type) => type.id == row['meal_type_id']),
    foodName: row['food_name'] as String,
    carbsG: (row['carbs_g'] as num).toDouble(),
    proteinG: (row['protein_g'] as num).toDouble(),
    fatG: (row['fat_g'] as num).toDouble(),
    note: row['note'] as String,
  );

  @override
  Future<List<MealEntry>> mealsForDate(String date) async {
    validatedLocalDate(date);
    final rows = await _database.query(
      'meal_entries',
      where: 'local_date = ?',
      whereArgs: [date],
      orderBy: 'rowid ASC',
    );
    return rows.map(_meal).toList();
  }

  @override
  Future<List<MealEntry>> allMeals() async {
    final rows = await _database.query(
      'meal_entries',
      orderBy: 'local_date ASC, rowid ASC',
    );
    return rows.map(_meal).toList();
  }

  @override
  Future<List<MealEntry>> mealsInRange(String startDate, String endDate) async {
    validatedLocalDate(startDate);
    validatedLocalDate(endDate);
    final rows = await _database.query(
      'meal_entries',
      where: 'local_date >= ? AND local_date <= ?',
      whereArgs: [startDate, endDate],
      orderBy: 'local_date ASC, rowid ASC',
    );
    return rows.map(_meal).toList();
  }

  @override
  Future<MealEntry> saveMeal(MealEntry entry) async {
    final normalized = validatedMealEntry(entry);
    final id = normalized.id.isEmpty ? _randomId() : normalized.id;
    final saved = MealEntry(
      id: id,
      date: normalized.date,
      type: normalized.type,
      foodName: normalized.foodName,
      carbsG: normalized.carbsG,
      proteinG: normalized.proteinG,
      fatG: normalized.fatG,
      note: normalized.note,
    );
    await _database.transaction((txn) async {
      await txn.insert('meal_entries', {
        'id': saved.id,
        'local_date': saved.date,
        'meal_type_id': saved.type.id,
        'food_name': saved.foodName,
        'carbs_g': saved.carbsG,
        'protein_g': saved.proteinG,
        'fat_g': saved.fatG,
        'note': saved.note,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    return saved;
  }

  @override
  Future<List<MealEntry>> saveMealsBatch(List<MealEntry> entries) async {
    if (entries.isEmpty) return const [];
    final prepared = <MealEntry>[];
    for (final entry in entries) {
      final normalized = validatedMealEntry(entry);
      final id = normalized.id.isEmpty ? _randomId() : normalized.id;
      prepared.add(
        MealEntry(
          id: id,
          date: normalized.date,
          type: normalized.type,
          foodName: normalized.foodName,
          carbsG: normalized.carbsG,
          proteinG: normalized.proteinG,
          fatG: normalized.fatG,
          note: normalized.note,
        ),
      );
    }
    await _database.transaction((txn) async {
      for (final saved in prepared) {
        await txn.insert('meal_entries', {
          'id': saved.id,
          'local_date': saved.date,
          'meal_type_id': saved.type.id,
          'food_name': saved.foodName,
          'carbs_g': saved.carbsG,
          'protein_g': saved.proteinG,
          'fat_g': saved.fatG,
          'note': saved.note,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    return prepared;
  }

  @override
  Future<void> deleteMeal(String id) async {
    if (id.trim().isEmpty) {
      throw ArgumentError('Meal ID cannot be empty');
    }
    await _database.transaction((txn) async {
      await txn.delete('meal_entries', where: 'id = ?', whereArgs: [id]);
    });
  }

  @override
  Future<void> deleteMealsBatch(List<String> ids) async {
    if (ids.isEmpty) return;
    for (final id in ids) {
      if (id.trim().isEmpty) {
        throw ArgumentError('Meal ID cannot be empty');
      }
    }
    await _database.transaction((txn) async {
      for (final id in ids) {
        await txn.delete('meal_entries', where: 'id = ?', whereArgs: [id]);
      }
    });
  }

  @override
  Future<List<MealEntry>> frequentFoods({MealType? type, int limit = 6}) async {
    if (limit <= 0) return const [];
    final results = <MealEntry>[];
    final seen = <(String, double, double, double)>{};

    void appendRows(List<Map<String, Object?>> rows) {
      for (final row in rows) {
        if (results.length >= limit) break;
        final entry = _meal(row);
        final key = (entry.foodName, entry.carbsG, entry.proteinG, entry.fatG);
        if (seen.add(key)) {
          results.add(entry);
        }
      }
    }

    if (type != null) {
      final typedRows = await _database.rawQuery(
        '''
        SELECT id, local_date, meal_type_id, food_name, carbs_g, protein_g, fat_g, note, MAX(rowid) AS latest_rowid
        FROM meal_entries
        WHERE meal_type_id = ?
        GROUP BY food_name, carbs_g, protein_g, fat_g
        ORDER BY COUNT(*) DESC, latest_rowid DESC
        LIMIT ?
        ''',
        [type.id, limit],
      );
      appendRows(typedRows);
    }

    if (results.length < limit) {
      final allRows = await _database.rawQuery(
        '''
        SELECT id, local_date, meal_type_id, food_name, carbs_g, protein_g, fat_g, note, MAX(rowid) AS latest_rowid
        FROM meal_entries
        GROUP BY food_name, carbs_g, protein_g, fat_g
        ORDER BY COUNT(*) DESC, latest_rowid DESC
        LIMIT ?
        ''',
        [limit],
      );
      appendRows(allRows);
    }

    return results;
  }

  DaySchedule _schedule(Map<String, Object?> row) => DaySchedule(
    kind: DayKind.values.byName(row['kind'] as String),
    time: row['time_slot_id'] == null
        ? null
        : TrainingTime.values.singleWhere(
            (time) => time.id == row['time_slot_id'],
          ),
    bodyParts: (jsonDecode(row['body_part_ids'] as String) as List)
        .map((id) => BodyPart.values.singleWhere((part) => part.id == id))
        .toList(),
    exerciseIds: (jsonDecode(row['exercise_ids'] as String) as List)
        .cast<String>(),
  );

  Map<String, Object?> _scheduleRow(DaySchedule schedule) => {
    'kind': schedule.kind.name,
    'time_slot_id': schedule.time?.id,
    'body_part_ids': encodeIds(schedule.bodyParts.map((part) => part.id)),
    'exercise_ids': encodeIds(schedule.exerciseIds),
  };

  @override
  Future<List<PlanDay>> planDays(String planId) async {
    final rows = await _database.query(
      'plan_days',
      where: 'plan_id = ?',
      whereArgs: [planId],
      orderBy: 'weekday',
    );
    return rows
        .map(
          (row) => PlanDay(
            planId: planId,
            weekday: row['weekday'] as int,
            schedule: _schedule(row),
          ),
        )
        .toList();
  }

  @override
  Future<List<DayOverride>> dayOverrides() async {
    final rows = await _database.query('day_overrides', orderBy: 'local_date');
    return rows
        .map(
          (row) => DayOverride(
            date: row['local_date'] as String,
            schedule: _schedule(row),
          ),
        )
        .toList();
  }

  @override
  Future<void> savePlanDay(PlanDay day) async {
    validateSchedule(day.schedule);
    if (day.weekday < 1 || day.weekday > 7) {
      throw ArgumentError('Invalid weekday');
    }
    await _database.transaction((txn) async {
      await _requirePlan(txn, day.planId);
      await txn.insert('plan_days', {
        'plan_id': day.planId,
        'weekday': day.weekday,
        ..._scheduleRow(day.schedule),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  @override
  Future<void> savePlanDaysBatch(String planId, List<PlanDay> days) async {
    final seenWeekdays = <int>{};
    for (final day in days) {
      if (day.planId != planId) {
        throw ArgumentError('PlanDay planId does not match target planId');
      }
      if (day.weekday < 1 || day.weekday > 7) {
        throw ArgumentError('Invalid weekday');
      }
      if (!seenWeekdays.add(day.weekday)) {
        throw ArgumentError('Duplicate weekday in plan days batch');
      }
      validateSchedule(day.schedule);
    }
    await _database.transaction((txn) async {
      await _requirePlan(txn, planId);
      for (final day in days) {
        await txn.insert('plan_days', {
          'plan_id': day.planId,
          'weekday': day.weekday,
          ..._scheduleRow(day.schedule),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  @override
  Future<void> saveDayOverride(DayOverride day) async {
    validatedLocalDate(day.date);
    validateSchedule(day.schedule);
    await _database.transaction((txn) async {
      await txn.insert('day_overrides', {
        'local_date': day.date,
        ..._scheduleRow(day.schedule),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  @override
  Future<void> clearDayOverride(String date) async {
    validatedLocalDate(date);
    await _database.transaction((txn) async {
      await txn.delete(
        'day_overrides',
        where: 'local_date = ?',
        whereArgs: [date],
      );
    });
  }

  @override
  Future<DaySchedule?> scheduleForDate(String planId, String date) async {
    final weekday = validatedLocalDate(date).weekday;
    return _database.transaction((txn) async {
      final overrides = await txn.query(
        'day_overrides',
        where: 'local_date = ?',
        whereArgs: [date],
      );
      if (overrides.isNotEmpty) return _schedule(overrides.single);
      final rows = await txn.query(
        'plan_days',
        where: 'plan_id = ? AND weekday = ?',
        whereArgs: [planId, weekday],
      );
      return rows.isEmpty ? null : _schedule(rows.single);
    });
  }

  Future<List<TrainingPlan>> _plans(DatabaseExecutor db) async {
    final rows = await db.query('training_plans', orderBy: 'rowid ASC');
    return rows
        .map(
          (row) => TrainingPlan(
            id: row['id'] as String,
            name: row['name'] as String,
            active: row['active'] == 1,
          ),
        )
        .toList();
  }

  @override
  Future<List<TrainingPlan>> plans() => _plans(_database);

  Future<void> _requirePlan(DatabaseExecutor db, String id) async {
    if ((await db.query(
      'training_plans',
      where: 'id = ?',
      whereArgs: [id],
    )).isEmpty) {
      throw StateError('Plan no longer exists');
    }
  }

  @override
  Future<List<TrainingPlan>> createPlan(String name) async {
    final normalized = validatedPlanName(name);
    final id = _randomId();
    return _database.transaction((txn) async {
      final existing = await _plans(txn);
      await txn.insert('training_plans', {
        'id': id,
        'name': normalized,
        'active': existing.any((plan) => plan.active) ? 0 : 1,
      });
      return _plans(txn);
    });
  }

  @override
  Future<List<TrainingPlan>> renamePlan(String id, String name) async {
    final normalized = validatedPlanName(name);
    return _database.transaction((txn) async {
      await _requirePlan(txn, id);
      await txn.update(
        'training_plans',
        {'name': normalized},
        where: 'id = ?',
        whereArgs: [id],
      );
      return _plans(txn);
    });
  }

  @override
  Future<List<TrainingPlan>> activatePlan(String id) =>
      _database.transaction((txn) async {
        await _requirePlan(txn, id);
        await txn.update('training_plans', {'active': 0}, where: 'active = 1');
        await txn.update(
          'training_plans',
          {'active': 1},
          where: 'id = ?',
          whereArgs: [id],
        );
        return _plans(txn);
      });

  @override
  Future<List<TrainingPlan>> deletePlan(String id) =>
      _database.transaction((txn) async {
        await _requirePlan(txn, id);
        await txn.delete('training_plans', where: 'id = ?', whereArgs: [id]);
        final remaining = await _plans(txn);
        if (remaining.isNotEmpty && !remaining.any((plan) => plan.active)) {
          await txn.update(
            'training_plans',
            {'active': 1},
            where: 'id = ?',
            whereArgs: [remaining.first.id],
          );
        }
        return _plans(txn);
      });

  @override
  Future<void> replaceAllData({
    required List<TrainingPlan> plans,
    required List<PlanDay> planDays,
    required List<DayOverride> dayOverrides,
    required List<WeightEntry> weights,
    required List<CheckIn> checkIns,
    required List<MealEntry> meals,
  }) async {
    final normalizedPlans = <TrainingPlan>[];
    final planIds = <String>{};
    var activeCount = 0;
    for (final plan in plans) {
      final id = plan.id.trim();
      if (id.isEmpty) {
        throw ArgumentError('Plan ID cannot be empty');
      }
      if (!planIds.add(id)) {
        throw ArgumentError('Duplicate plan ID: $id');
      }
      final name = validatedPlanName(plan.name);
      if (plan.active) activeCount++;
      normalizedPlans.add(
        TrainingPlan(id: id, name: name, active: plan.active),
      );
    }
    if (activeCount > 1) {
      throw ArgumentError('At most one active plan is allowed');
    }

    final normalizedPlanDays = <PlanDay>[];
    final seenPlanDays = <(String, int)>{};
    for (final day in planDays) {
      final planId = day.planId.trim();
      if (!planIds.contains(planId)) {
        throw ArgumentError('PlanDay references unknown planId: ${day.planId}');
      }
      if (day.weekday < 1 || day.weekday > 7) {
        throw ArgumentError('Invalid weekday');
      }
      if (!seenPlanDays.add((planId, day.weekday))) {
        throw ArgumentError('Duplicate plan day for $planId/${day.weekday}');
      }
      validateSchedule(day.schedule);
      normalizedPlanDays.add(
        PlanDay(planId: planId, weekday: day.weekday, schedule: day.schedule),
      );
    }

    final seenOverrideDates = <String>{};
    for (final override in dayOverrides) {
      validatedLocalDate(override.date);
      if (!seenOverrideDates.add(override.date)) {
        throw ArgumentError('Duplicate day override date: ${override.date}');
      }
      validateSchedule(override.schedule);
    }

    final seenWeightDates = <String>{};
    for (final weight in weights) {
      validatedLocalDate(weight.date);
      validatedWeightKg(weight.kilograms);
      if (!seenWeightDates.add(weight.date)) {
        throw ArgumentError('Duplicate weight date: ${weight.date}');
      }
    }

    final seenCheckInDates = <String>{};
    for (final checkIn in checkIns) {
      validateCheckIn(checkIn);
      if (!seenCheckInDates.add(checkIn.date)) {
        throw ArgumentError('Duplicate check-in date: ${checkIn.date}');
      }
    }

    final normalizedMeals = <MealEntry>[];
    final seenMealIds = <String>{};
    for (final meal in meals) {
      final normalized = validatedMealEntry(meal);
      if (normalized.id.isEmpty) {
        throw ArgumentError('Meal ID cannot be empty');
      }
      if (!seenMealIds.add(normalized.id)) {
        throw ArgumentError('Duplicate meal ID: ${normalized.id}');
      }
      normalizedMeals.add(normalized);
    }

    await _database.transaction((txn) async {
      await txn.delete('photos');
      await txn.delete('meal_entries');
      await txn.delete('check_ins');
      await txn.delete('weight_entries');
      await txn.delete('day_overrides');
      await txn.delete('plan_days');
      await txn.delete('training_plans');

      for (final plan in normalizedPlans) {
        await txn.insert('training_plans', {
          'id': plan.id,
          'name': plan.name,
          'active': plan.active ? 1 : 0,
        });
      }
      for (final day in normalizedPlanDays) {
        await txn.insert('plan_days', {
          'plan_id': day.planId,
          'weekday': day.weekday,
          ..._scheduleRow(day.schedule),
        });
      }
      for (final override in dayOverrides) {
        await txn.insert('day_overrides', {
          'local_date': override.date,
          ..._scheduleRow(override.schedule),
        });
      }
      for (final weight in weights) {
        await txn.insert('weight_entries', {
          'local_date': weight.date,
          'kilograms': weight.kilograms,
        });
      }
      for (final checkIn in checkIns) {
        await txn.insert('check_ins', {
          'local_date': checkIn.date,
          'kind': checkIn.kind.name,
          'body_part_ids': encodeIds(checkIn.bodyParts.map((part) => part.id)),
          'completed_at': checkIn.completedAt.toUtc().toIso8601String(),
        });
      }
      for (final meal in normalizedMeals) {
        await txn.insert('meal_entries', {
          'id': meal.id,
          'local_date': meal.date,
          'meal_type_id': meal.type.id,
          'food_name': meal.foodName,
          'carbs_g': meal.carbsG,
          'protein_g': meal.proteinG,
          'fat_g': meal.fatG,
          'note': meal.note,
        });
      }
    });
  }

  @override
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
