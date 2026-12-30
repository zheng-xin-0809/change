import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fit_notes/data/accent_store.dart';
import 'package:fit_notes/data/language_store.dart';
import 'package:fit_notes/data/local_record_store.dart';
import 'package:fit_notes/data/nutrition_config_store.dart';
import 'package:fit_notes/data/theme_store.dart';
import 'package:fit_notes/domain/accent_color.dart';
import 'package:fit_notes/domain/models.dart';
import 'package:fit_notes/domain/nutrition_config.dart';
import 'package:fit_notes/ui/app.dart';
import 'package:fit_notes/ui/app_controller.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android native preferences and SQLite persist across app recreation',
    (tester) async {
      final documents = await getApplicationDocumentsDirectory();
      final isolated = await Directory(
        p.join(documents.path, 'integration_test_data'),
      ).create(recursive: true);
      const preferenceKey = 'integration_test.locale_mode';
      const accentPreferenceKey = 'integration_test.accent_hex';
      const nutritionPreferenceKey = 'integration_test.nutrition_config';
      const themePreferenceKey = 'integration_test.theme_mode';
      final preferences = SharedPreferencesAsync();
      LocalRecordStore newStore() => LocalRecordStore(
        databasePath: p.join(isolated.path, 'test.db'),
        documentsDirectory: () async => isolated,
      );
      var store = newStore();
      var controller = AppController(
        languageStore: LocalLanguageStore(key: preferenceKey),
        accentStore: LocalAccentStore(key: accentPreferenceKey),
        themeModeStore: LocalThemeModeStore(key: themePreferenceKey),
        nutritionConfigStore: LocalNutritionConfigStore(
          key: nutritionPreferenceKey,
        ),
        records: store,
      );
      try {
        await preferences.remove(preferenceKey);
        await preferences.remove(accentPreferenceKey);
        await preferences.remove(nutritionPreferenceKey);
        await preferences.remove(themePreferenceKey);
        await controller.initialize();
        await tester.pumpWidget(FitNotesApp(controller: controller));
        await tester.pumpAndSettle();
        await controller.setAccent(AccentColor.parse('#D04020')!);
        await controller.setThemeMode(ThemeMode.dark);
        await controller.setNutritionConfig(
          NutritionConfig(
            trainingRates: const MacroRates(
              carbsPerKg: 3.5,
              proteinPerKg: 2.2,
              fatPerKg: 0.8,
            ),
            restRates: NutritionConfig.defaults.restRates,
            splits: NutritionConfig.defaults.splits,
          ),
        );
        await controller.setLanguage(LanguageMode.en);
        await controller.createPlan('力量 Plan');
        await controller.createPlan('Weekend');
        await controller.activatePlan(controller.plans.last.id);
        await controller.renamePlan(controller.plans.last.id, 'Weekend 自填');
        await controller.saveWeeklySchedule(
          1,
          const DaySchedule(
            kind: DayKind.training,
            time: TrainingTime.beforeLunch,
            bodyParts: [BodyPart.back, BodyPart.upperArms],
          ),
        );
        await controller.saveDateSchedule(
          '2026-10-12',
          const DaySchedule(kind: DayKind.rest),
        );
        await controller.saveDateSchedule(
          '2026-10-07',
          const DaySchedule(
            kind: DayKind.training,
            time: TrainingTime.afterBreakfast,
            bodyParts: [BodyPart.chest],
          ),
        );
        await controller.completeDate('2026-10-07');
        await controller.saveDateSchedule(
          '2026-10-07',
          const DaySchedule(kind: DayKind.rest),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('nav_2')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('record_weight')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('weight_input')),
          '65.5',
        );
        await tester.tap(find.byKey(const ValueKey('save_weight')));
        await tester.pumpAndSettle();
        final today = localDateKey(DateTime.now());
        await controller.saveMeal(
          MealEntry(
            id: '',
            date: today,
            type: MealType.breakfast,
            foodName: 'Oats',
            carbsG: 45,
            proteinG: 20,
            fatG: 8,
          ),
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        controller.dispose();
        await store.close();
        store = newStore();
        controller = AppController(
          languageStore: LocalLanguageStore(key: preferenceKey),
          accentStore: LocalAccentStore(key: accentPreferenceKey),
          themeModeStore: LocalThemeModeStore(key: themePreferenceKey),
          nutritionConfigStore: LocalNutritionConfigStore(
            key: nutritionPreferenceKey,
          ),
          records: store,
        );
        await controller.initialize();
        expect(controller.locale, const Locale('en'));
        expect(controller.accentColor.hex, '#D04020');
        expect(controller.themeMode, ThemeMode.dark);
        expect(controller.nutritionConfig.trainingRates.carbsPerKg, 3.5);
        expect(controller.mealsForDate(today), hasLength(1));
        expect(controller.plans, hasLength(2));
        expect(controller.activePlan!.name, 'Weekend 自填');
        expect(controller.checkInFor('2026-10-07')!.kind, DayKind.training);
        expect(controller.checkInFor('2026-10-07')!.bodyParts, [
          BodyPart.chest,
        ]);
        await controller.removeCheckIn('2026-10-07');
        expect(controller.checkInFor('2026-10-07'), isNull);
        expect(controller.weeklySchedule(1)!.time, TrainingTime.beforeLunch);
        expect(controller.weeklySchedule(1)!.bodyParts, [
          BodyPart.back,
          BodyPart.upperArms,
        ]);
        expect(controller.scheduleForDate('2026-10-12')!.kind, DayKind.rest);
        await controller.restoreDateSchedule('2026-10-12');
        expect(
          controller.scheduleForDate('2026-10-12')!.kind,
          DayKind.training,
        );
        expect(
          (await store.weightFor(localDateKey(DateTime.now())))!.kilograms,
          65.5,
        );
        expect(store.mediaDirectory!.existsSync(), isTrue);
        await tester.pumpWidget(FitNotesApp(controller: controller));
        await tester.pumpAndSettle();
        expect(find.text('One day at a time'), findsOneWidget);
        expect(find.text('65.5 kg'), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
        await store.close();
        await preferences.remove(preferenceKey);
        await preferences.remove(accentPreferenceKey);
        await preferences.remove(nutritionPreferenceKey);
        await preferences.remove(themePreferenceKey);
        await isolated.delete(recursive: true);
      }
    },
  );
}
