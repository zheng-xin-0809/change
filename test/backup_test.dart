import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:fit_notes/data/local_record_store.dart';
import 'package:fit_notes/domain/accent_color.dart';
import 'package:fit_notes/domain/models.dart';
import 'package:fit_notes/domain/nutrition_config.dart';
import 'package:fit_notes/domain/plan_templates.dart';
import 'package:fit_notes/services/backup_service.dart';

void main() {
  sqfliteFfiInit();

  test('backup JSON encodes and parses full app state cleanly', () {
    final payload = BackupPayload(
      exportedAt: DateTime.utc(2026, 12, 30, 5, 0),
      languageMode: LanguageMode.zh,
      themeMode: ThemeMode.dark,
      accentColor: AccentColor.parse('#0B63CE')!,
      nutritionConfig: NutritionConfig.defaults,
      plans: const [
        TrainingPlan(id: 'p1', name: '推拉腿', active: true),
        TrainingPlan(id: 'p2', name: '周末', active: false),
      ],
      planDays: const [
        PlanDay(
          planId: 'p1',
          weekday: 1,
          schedule: DaySchedule(
            kind: DayKind.training,
            time: TrainingTime.beforeLunch,
            bodyParts: [BodyPart.chest, BodyPart.shoulders],
          ),
        ),
        PlanDay(
          planId: 'p1',
          weekday: 7,
          schedule: DaySchedule(kind: DayKind.rest),
        ),
      ],
      dayOverrides: const [
        DayOverride(
          date: '2026-10-12',
          schedule: DaySchedule(kind: DayKind.rest),
        ),
      ],
      weights: const [
        WeightEntry(date: '2026-10-11', kilograms: 70.4),
        WeightEntry(date: '2026-10-12', kilograms: 70.0),
      ],
      checkIns: [
        CheckIn(
          date: '2026-10-12',
          kind: DayKind.training,
          bodyParts: const [BodyPart.chest],
          completedAt: DateTime.utc(2026, 10, 12, 12),
        ),
      ],
      meals: const [
        MealEntry(
          id: 'm1',
          date: '2026-10-12',
          type: MealType.breakfast,
          foodName: '燕麦鸡蛋',
          carbsG: 50,
          proteinG: 30,
          fatG: 12,
          note: '加黑咖啡',
        ),
      ],
    );

    final json = encodeBackup(payload);
    final parsed = parseBackup(json);
    expect(parsed.formatVersion, 1);
    expect(parsed.themeMode, ThemeMode.dark);
    expect(parsed.accentColor.hex, '#0B63CE');
    expect(parsed.plans, hasLength(2));
    expect(parsed.planDays, hasLength(2));
    expect(parsed.dayOverrides, hasLength(1));
    expect(parsed.weights, hasLength(2));
    expect(parsed.checkIns, hasLength(1));
    expect(parsed.meals.single.foodName, '燕麦鸡蛋');
  });

  test('parseBackup rejects corrupt JSON and constraint violations', () {
    expect(() => parseBackup('not json'), throwsFormatException);
    expect(() => parseBackup('{"formatVersion": 99}'), throwsFormatException);
    expect(
      () => parseBackup('''
{
  "formatVersion": 1,
  "exportedAt": "2026-12-30T00:00:00Z",
  "languageMode": "zh",
  "themeMode": "dark",
  "accentHex": "#166A58",
  "nutritionConfig": ${NutritionConfig.defaults.encode()},
  "plans": [
    {"id": "a", "name": "A", "active": true},
    {"id": "b", "name": "B", "active": true}
  ],
  "planDays": [],
  "dayOverrides": [],
  "weights": [],
  "checkIns": [],
  "meals": []
}
'''),
      throwsA(anyOf(isA<FormatException>(), isA<ArgumentError>())),
    );
  });

  test('SQLite replaceAllData and savePlanDaysBatch survive reopen', () async {
    final dir = await Directory.systemTemp.createTemp('fit_notes_backup_');
    final dbPath = p.join(dir.path, 'backup.db');
    LocalRecordStore makeStore() => LocalRecordStore(
      factory: databaseFactoryFfi,
      databasePath: dbPath,
      documentsDirectory: () async => dir,
    );
    var store = makeStore();
    try {
      await store.initialize();
      final plan = (await store.createPlan('旧计划')).single;
      final template = buildWeeklyTemplate(PlanTemplateId.ppl);
      await store.savePlanDaysBatch(
        plan.id,
        template.entries
            .map(
              (e) =>
                  PlanDay(planId: plan.id, weekday: e.key, schedule: e.value),
            )
            .toList(),
      );
      expect(await store.planDays(plan.id), hasLength(7));

      await store.replaceAllData(
        plans: const [TrainingPlan(id: 'restored', name: '恢复计划', active: true)],
        planDays: const [
          PlanDay(
            planId: 'restored',
            weekday: 1,
            schedule: DaySchedule(kind: DayKind.rest),
          ),
        ],
        dayOverrides: const [],
        weights: const [WeightEntry(date: '2026-10-12', kilograms: 68.5)],
        checkIns: const [],
        meals: const [
          MealEntry(
            id: 'm1',
            date: '2026-10-12',
            type: MealType.breakfast,
            foodName: '恢复早餐',
            carbsG: 40,
            proteinG: 25,
            fatG: 8,
          ),
        ],
      );
      await store.close();
      store = makeStore();
      await store.initialize();
      expect((await store.plans()).single.name, '恢复计划');
      expect((await store.latestWeight())!.kilograms, 68.5);
      expect(
        (await store.mealsInRange('2026-10-10', '2026-10-12')).single.foodName,
        '恢复早餐',
      );
    } finally {
      await store.close();
      await dir.delete(recursive: true);
    }
  });
}
