import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:fit_notes/data/local_record_store.dart';
import 'package:fit_notes/domain/models.dart';

void main() {
  sqfliteFfiInit();
  late Directory temporary;
  late String path;
  late LocalRecordStore store;
  LocalRecordStore createStore() => LocalRecordStore(
    factory: databaseFactoryFfi,
    databasePath: path,
    documentsDirectory: () async => temporary,
  );

  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('fit_notes_test_');
    path = p.join(temporary.path, 'records.db');
    store = createStore();
    await store.initialize();
  });
  tearDown(() async {
    await store.close();
    await temporary.delete(recursive: true);
  });

  test(
    'weight survives reopening; same date updates while other days remain',
    () async {
      expect(await store.latestWeight(), isNull);
      await store.saveWeight(
        const WeightEntry(date: '2026-10-06', kilograms: 67),
      );
      await store.saveWeight(
        const WeightEntry(date: '2026-10-07', kilograms: 66.5),
      );
      await store.saveWeight(
        const WeightEntry(date: '2026-10-07', kilograms: 66.2),
      );
      await store.close();
      store = createStore();
      await store.initialize();
      expect((await store.latestWeight())!.kilograms, 66.2);
      expect((await store.weightFor('2026-10-06'))!.kilograms, 67);
      expect(await store.weightFor('2026-10-08'), isNull);
      final recent = await store.recentWeights(limit: 5);
      expect(recent.map((e) => e.date), ['2026-10-06', '2026-10-07']);
      expect(recent.map((e) => e.kilograms), [67, 66.2]);
      expect((await store.recentWeights(limit: 1)).single.date, '2026-10-07');
      expect(store.mediaDirectory!.existsSync(), isTrue);
      final db = await databaseFactoryFfi.openDatabase(path);
      expect(await db.getVersion(), LocalRecordStore.schemaVersion);
      expect(
        (await db.rawQuery('SELECT count(*) FROM weight_entries'))
            .single
            .values
            .single,
        2,
      );
    },
  );

  test(
    'invalid values are rejected without overwriting existing data',
    () async {
      await store.saveWeight(
        const WeightEntry(date: '2026-10-07', kilograms: 65),
      );
      for (final value in [
        0.0,
        -1.0,
        500.1,
        1e308,
        double.nan,
        double.infinity,
      ]) {
        await expectLater(
          store.saveWeight(WeightEntry(date: '2026-10-07', kilograms: value)),
          throwsArgumentError,
        );
      }
      await expectLater(
        store.saveWeight(const WeightEntry(date: '2026-02-30', kilograms: 65)),
        throwsArgumentError,
      );
      expect((await store.latestWeight())!.kilograms, 65);
    },
  );

  test(
    'schema enforces parent references, single active plan and fixed IDs',
    () async {
      final db = await databaseFactoryFfi.openDatabase(path);
      await db.insert('training_plans', {
        'id': 'a',
        'name': '我的 Plan',
        'active': 1,
      });
      await expectLater(
        db.insert('training_plans', {
          'id': 'b',
          'name': 'Another',
          'active': 1,
        }),
        throwsA(isA<DatabaseException>()),
      );
      await expectLater(
        db.insert('photos', {
          'id': 'p',
          'meal_entry_id': 'missing',
          'relative_path': 'media/p.jpg',
        }),
        throwsA(isA<DatabaseException>()),
      );
      await db.insert('plan_days', {
        'plan_id': 'a',
        'weekday': 1,
        'kind': 'rest',
      });
      await expectLater(
        db.insert('plan_days', {'plan_id': 'a', 'weekday': 8, 'kind': 'rest'}),
        throwsA(isA<DatabaseException>()),
      );
      await db.insert('meal_entries', {
        'id': 'meal',
        'local_date': '2026-10-07',
        'meal_type_id': MealType.breakfast.id,
        'food_name': '鸡蛋 egg',
        'carbs_g': 0,
        'protein_g': 6,
        'fat_g': 5,
        'note': '自填 note',
      });
      final meal = (await db.query('meal_entries')).single;
      expect(meal['food_name'], '鸡蛋 egg');
      expect(meal['note'], '自填 note');
      await db.delete('training_plans', where: 'id = ?', whereArgs: ['a']);
      expect(await db.query('plan_days'), isEmpty);
    },
  );

  test(
    'plan CRUD persists, switches atomically and deletes only its schedule',
    () async {
      var plans = await store.createPlan('  我的 Plan  ');
      final first = plans.single;
      expect(first.name, '我的 Plan');
      expect(first.active, isTrue);
      plans = await store.createPlan('第二个');
      final second = plans.last;
      expect(plans.first.active, isTrue);
      expect(second.active, isFalse);
      expect(second.id, isNot(first.id));
      await store.activatePlan(second.id);
      await store.renamePlan(second.id, '  Renamed 自填  ');
      await store.close();
      store = createStore();
      await store.initialize();
      plans = await store.plans();
      expect(plans.map((p) => p.id), [first.id, second.id]);
      expect(plans.where((p) => p.active).single.id, second.id);
      expect(plans.last.name, 'Renamed 自填');
      final db = await databaseFactoryFfi.openDatabase(path);
      await db.insert('plan_days', {
        'plan_id': second.id,
        'weekday': 1,
        'kind': 'rest',
      });
      await db.insert('check_ins', {
        'local_date': '2026-10-09',
        'kind': 'rest',
        'completed_at': '2026-10-09T12:00:00',
      });
      await store.saveWeight(
        const WeightEntry(date: '2026-10-09', kilograms: 65),
      );
      plans = await store.deletePlan(second.id);
      expect(plans.single.id, first.id);
      expect(plans.single.active, isTrue);
      expect(await db.query('plan_days'), isEmpty);
      expect(await db.query('check_ins'), hasLength(1));
      expect((await store.latestWeight())!.kilograms, 65);
      expect(await store.deletePlan(first.id), isEmpty);
      expect((await store.createPlan('新计划')).single.active, isTrue);
    },
  );

  test(
    'invalid plan names and missing IDs do not alter active selection',
    () async {
      final first = (await store.createPlan('保留')).single;
      for (final name in ['', '   ', List.filled(61, '中').join()]) {
        await expectLater(store.createPlan(name), throwsArgumentError);
        await expectLater(
          store.renamePlan(first.id, name),
          throwsArgumentError,
        );
      }
      await expectLater(store.activatePlan('missing'), throwsStateError);
      await expectLater(store.renamePlan('missing', 'valid'), throwsStateError);
      await expectLater(store.deletePlan('missing'), throwsStateError);
      expect((await store.plans()).single.name, '保留');
      expect((await store.plans()).single.active, isTrue);
      // A failed insert must roll back the entire active-plan switch.
      final second = (await store.createPlan('另一个')).last;
      final db = await databaseFactoryFfi.openDatabase(path);
      await db.execute(
        "CREATE TRIGGER fail_activation BEFORE UPDATE OF active ON training_plans WHEN NEW.active = 1 BEGIN SELECT RAISE(ABORT, 'test failure'); END",
      );
      await expectLater(
        store.activatePlan(second.id),
        throwsA(isA<DatabaseException>()),
      );
      expect((await store.plans()).where((p) => p.active).single.id, first.id);
    },
  );

  test(
    'check-in snapshots survive plan changes, deletion and reopening',
    () async {
      final plan = (await store.createPlan('History')).single;
      final completed = DateTime.utc(2026, 10, 12, 6);
      final training = CheckIn(
        date: '2026-10-07',
        kind: DayKind.training,
        bodyParts: [BodyPart.chest, BodyPart.upperArms],
        completedAt: completed,
      );
      final rest = CheckIn(
        date: '2026-10-08',
        kind: DayKind.rest,
        bodyParts: const [],
        completedAt: completed,
      );
      await store.saveCheckIn(training);
      await store.saveCheckIn(rest);
      await store.savePlanDay(
        PlanDay(
          planId: plan.id,
          weekday: 3,
          schedule: const DaySchedule(kind: DayKind.rest),
        ),
      );
      await store.saveDayOverride(
        const DayOverride(
          date: '2026-10-07',
          schedule: DaySchedule(kind: DayKind.rest),
        ),
      );
      await store.deletePlan(plan.id);
      await expectLater(
        store.saveCheckIn(
          CheckIn(
            date: training.date,
            kind: DayKind.rest,
            bodyParts: const [],
            completedAt: completed,
          ),
        ),
        throwsA(isA<DatabaseException>()),
      );
      await store.close();
      store = createStore();
      await store.initialize();
      final entries = await store.checkIns();
      expect(entries.map((e) => e.date), ['2026-10-07', '2026-10-08']);
      expect(entries.first.kind, DayKind.training);
      expect(entries.first.bodyParts, [BodyPart.chest, BodyPart.upperArms]);
      expect(entries.first.completedAt.isAtSameMomentAs(completed), isTrue);
      expect(entries.last.kind, DayKind.rest);
      expect(entries.last.bodyParts, isEmpty);
      final db = await databaseFactoryFfi.openDatabase(path);
      expect(
        (await db.query(
          'check_ins',
          where: 'kind = ?',
          whereArgs: ['training'],
        )).single['body_part_ids'],
        '["chest","upper_arms"]',
      );
      await store.deleteCheckIn('2026-10-07');
      expect((await store.checkIns()).single.date, '2026-10-08');
      expect((await store.dayOverrides()).single.date, '2026-10-07');
      await store.close();
      store = createStore();
      await store.initialize();
      expect(await store.checkIns(), hasLength(1));
    },
  );

  test('invalid and failed check-in writes retain saved history', () async {
    final completed = DateTime.utc(2026, 10, 12, 6);
    final rest = CheckIn(
      date: '2026-10-08',
      kind: DayKind.rest,
      bodyParts: const [],
      completedAt: completed,
    );
    await store.saveCheckIn(rest);
    for (final invalid in [
      CheckIn(
        date: '2026-02-30',
        kind: DayKind.rest,
        bodyParts: const [],
        completedAt: completed,
      ),
      CheckIn(
        date: '2026-10-13',
        kind: DayKind.rest,
        bodyParts: const [],
        completedAt: completed,
      ),
      CheckIn(
        date: rest.date,
        kind: DayKind.training,
        bodyParts: const [],
        completedAt: completed,
      ),
      CheckIn(
        date: rest.date,
        kind: DayKind.rest,
        bodyParts: const [BodyPart.back],
        completedAt: completed,
      ),
      CheckIn(
        date: rest.date,
        kind: DayKind.training,
        bodyParts: const [BodyPart.back, BodyPart.back],
        completedAt: completed,
      ),
    ]) {
      await expectLater(store.saveCheckIn(invalid), throwsArgumentError);
    }
    await expectLater(store.deleteCheckIn('2026-02-30'), throwsArgumentError);
    final db = await databaseFactoryFfi.openDatabase(path);
    await db.execute(
      "CREATE TRIGGER fail_checkin BEFORE INSERT ON check_ins BEGIN SELECT RAISE(ABORT, 'test failure'); END",
    );
    await expectLater(
      store.saveCheckIn(
        CheckIn(
          date: '2026-10-09',
          kind: DayKind.rest,
          bodyParts: const [],
          completedAt: completed,
        ),
      ),
      throwsA(isA<DatabaseException>()),
    );
    await db.execute(
      "CREATE TRIGGER fail_remove_checkin BEFORE DELETE ON check_ins BEGIN SELECT RAISE(ABORT, 'test failure'); END",
    );
    await expectLater(
      store.deleteCheckIn(rest.date),
      throwsA(isA<DatabaseException>()),
    );
    expect((await store.checkIns()).single.date, rest.date);
  });

  test(
    'seven-day schedules repeat across weeks, overrides survive reopening',
    () async {
      final id = (await store.createPlan('Week')).single.id;
      const training = DaySchedule(
        kind: DayKind.training,
        time: TrainingTime.beforeDinner,
        bodyParts: [BodyPart.chest, BodyPart.upperArms],
      );
      const rest = DaySchedule(kind: DayKind.rest);
      for (var weekday = 1; weekday <= 7; weekday++) {
        await store.savePlanDay(
          PlanDay(
            planId: id,
            weekday: weekday,
            schedule: weekday.isOdd ? training : rest,
          ),
        );
      }
      expect(await store.planDays(id), hasLength(7));
      for (var offset = 0; offset < 14; offset++) {
        final date = localDateKey(
          DateTime(2026, 10, 12).add(Duration(days: offset)),
        );
        final schedule = (await store.scheduleForDate(id, date))!;
        expect(
          schedule.kind,
          (offset % 7 + 1).isOdd ? DayKind.training : DayKind.rest,
        );
      }
      await store.saveDayOverride(
        const DayOverride(date: '2026-10-12', schedule: rest),
      );
      expect(
        (await store.scheduleForDate(id, '2026-10-12'))!.kind,
        DayKind.rest,
      );
      expect(
        (await store.scheduleForDate(id, '2026-10-19'))!.kind,
        DayKind.training,
      );
      await store.close();
      store = createStore();
      await store.initialize();
      expect(await store.planDays(id), hasLength(7));
      expect((await store.dayOverrides()).single.date, '2026-10-12');
      await store.clearDayOverride('2026-10-12');
      final restored = (await store.scheduleForDate(id, '2026-10-12'))!;
      expect(restored.time, TrainingTime.beforeDinner);
      expect(restored.bodyParts, [BodyPart.chest, BodyPart.upperArms]);
      final db = await databaseFactoryFfi.openDatabase(path);
      expect(
        (await db.query(
          'plan_days',
          where: 'weekday = 1',
        )).single['body_part_ids'],
        '["chest","upper_arms"]',
      );
      final second = (await store.createPlan('Other')).last.id;
      expect(await store.scheduleForDate(second, '2026-10-12'), isNull);
      await store.saveDayOverride(
        const DayOverride(date: '2026-10-12', schedule: rest),
      );
      expect(
        (await store.scheduleForDate(second, '2026-10-12'))!.kind,
        DayKind.rest,
      );
      await store.deletePlan(id);
      expect(await store.planDays(id), isEmpty);
      expect(await store.dayOverrides(), hasLength(1));
    },
  );

  test(
    'schedule validation and failed writes preserve existing arrangements',
    () async {
      final id = (await store.createPlan('Week')).single.id;
      const rest = DaySchedule(kind: DayKind.rest);
      await store.savePlanDay(PlanDay(planId: id, weekday: 1, schedule: rest));
      for (final invalid in [
        const DaySchedule(kind: DayKind.training),
        const DaySchedule(
          kind: DayKind.training,
          time: TrainingTime.beforeLunch,
        ),
        const DaySchedule(kind: DayKind.training, bodyParts: [BodyPart.chest]),
        const DaySchedule(kind: DayKind.rest, time: TrainingTime.beforeLunch),
        const DaySchedule(kind: DayKind.rest, bodyParts: [BodyPart.chest]),
        const DaySchedule(kind: DayKind.rest, exerciseIds: ['x']),
      ]) {
        await expectLater(
          store.savePlanDay(PlanDay(planId: id, weekday: 1, schedule: invalid)),
          throwsArgumentError,
        );
        await expectLater(
          store.saveDayOverride(
            DayOverride(date: '2026-10-12', schedule: invalid),
          ),
          throwsArgumentError,
        );
      }
      for (final date in ['2026-02-30', '2026-1-1', '2026-10-12T00:00:00Z']) {
        await expectLater(
          store.saveDayOverride(DayOverride(date: date, schedule: rest)),
          throwsArgumentError,
        );
        await expectLater(store.clearDayOverride(date), throwsArgumentError);
      }
      for (final weekday in [0, 8]) {
        await expectLater(
          store.savePlanDay(
            PlanDay(planId: id, weekday: weekday, schedule: rest),
          ),
          throwsArgumentError,
        );
      }
      await expectLater(
        store.savePlanDay(
          const PlanDay(planId: 'missing', weekday: 1, schedule: rest),
        ),
        throwsStateError,
      );
      final db = await databaseFactoryFfi.openDatabase(path);
      await db.execute(
        "CREATE TRIGGER fail_schedule BEFORE INSERT ON plan_days BEGIN SELECT RAISE(ABORT, 'test failure'); END",
      );
      const training = DaySchedule(
        kind: DayKind.training,
        time: TrainingTime.afterDinner,
        bodyParts: [BodyPart.back],
      );
      await expectLater(
        store.savePlanDay(PlanDay(planId: id, weekday: 1, schedule: training)),
        throwsA(isA<DatabaseException>()),
      );
      expect((await store.planDays(id)).single.schedule.kind, DayKind.rest);
      await store.saveDayOverride(
        const DayOverride(date: '2026-10-12', schedule: rest),
      );
      await db.execute(
        "CREATE TRIGGER fail_override BEFORE INSERT ON day_overrides BEGIN SELECT RAISE(ABORT, 'test failure'); END",
      );
      await expectLater(
        store.saveDayOverride(
          const DayOverride(date: '2026-10-12', schedule: training),
        ),
        throwsA(isA<DatabaseException>()),
      );
      expect((await store.dayOverrides()).single.schedule.kind, DayKind.rest);
      await db.execute(
        "CREATE TRIGGER fail_clear BEFORE DELETE ON day_overrides BEGIN SELECT RAISE(ABORT, 'test failure'); END",
      );
      await expectLater(
        store.clearDayOverride('2026-10-12'),
        throwsA(isA<DatabaseException>()),
      );
      expect(await store.dayOverrides(), hasLength(1));
    },
  );

  test(
    'meal entries persist across reopening, validate inputs and delete cleanly',
    () async {
      final first = await store.saveMeal(
        const MealEntry(
          id: '',
          date: '2026-10-12',
          type: MealType.breakfast,
          foodName: '  燕麦 Oats  ',
          carbsG: 50,
          proteinG: 25.5,
          fatG: 8,
          note: '  热牛奶  ',
        ),
      );
      expect(first.id, isNotEmpty);
      expect(first.foodName, '燕麦 Oats');
      expect(first.note, '热牛奶');

      final updated = await store.saveMeal(
        MealEntry(
          id: first.id,
          date: '2026-10-12',
          type: MealType.breakfast,
          foodName: '燕麦加鸡蛋',
          carbsG: 55,
          proteinG: 32,
          fatG: 12,
        ),
      );
      expect(updated.id, first.id);

      await store.saveMeal(
        const MealEntry(
          id: '',
          date: '2026-10-13',
          type: MealType.postWorkout,
          foodName: '鸡胸米饭',
          carbsG: 70,
          proteinG: 40,
          fatG: 5,
        ),
      );

      for (final invalid in [
        const MealEntry(
          id: '',
          date: '2026-02-30',
          type: MealType.breakfast,
          foodName: 'Oats',
          carbsG: 10,
          proteinG: 10,
          fatG: 5,
        ),
        const MealEntry(
          id: '',
          date: '2026-10-12',
          type: MealType.breakfast,
          foodName: '   ',
          carbsG: 10,
          proteinG: 10,
          fatG: 5,
        ),
        const MealEntry(
          id: '',
          date: '2026-10-12',
          type: MealType.breakfast,
          foodName: 'Oats',
          carbsG: -1,
          proteinG: 10,
          fatG: 5,
        ),
      ]) {
        await expectLater(store.saveMeal(invalid), throwsArgumentError);
      }

      await store.close();
      store = createStore();
      await store.initialize();

      final day12 = await store.mealsForDate('2026-10-12');
      expect(day12, hasLength(1));
      expect(day12.single.foodName, '燕麦加鸡蛋');
      expect(day12.single.carbsG, 55);
      expect(await store.mealsForDate('2026-10-13'), hasLength(1));

      await store.deleteMeal(first.id);
      expect(await store.mealsForDate('2026-10-12'), isEmpty);
      expect(await store.mealsForDate('2026-10-13'), hasLength(1));

      // Batch save, frequent foods priority & batch delete.
      final batch = await store.saveMealsBatch(const [
        MealEntry(
          id: '',
          date: '2026-10-14',
          type: MealType.breakfast,
          foodName: '牛奶燕麦',
          carbsG: 45,
          proteinG: 20,
          fatG: 8,
        ),
        MealEntry(
          id: '',
          date: '2026-10-15',
          type: MealType.breakfast,
          foodName: '牛奶燕麦',
          carbsG: 45,
          proteinG: 20,
          fatG: 8,
        ),
        MealEntry(
          id: '',
          date: '2026-10-15',
          type: MealType.postWorkout,
          foodName: '乳清蛋白香蕉',
          carbsG: 30,
          proteinG: 25,
          fatG: 2,
        ),
      ]);
      expect(batch, hasLength(3));
      final breakfastTop = await store.frequentFoods(
        type: MealType.breakfast,
        limit: 3,
      );
      expect(breakfastTop.first.foodName, '牛奶燕麦');
      expect(breakfastTop.length, greaterThanOrEqualTo(2));

      await store.deleteMealsBatch(batch.map((e) => e.id).toList());
      expect(await store.mealsForDate('2026-10-14'), isEmpty);
      expect(await store.mealsForDate('2026-10-15'), isEmpty);
    },
  );
}
