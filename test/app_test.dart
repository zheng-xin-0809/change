import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:fit_notes/domain/models.dart';
import 'package:fit_notes/domain/accent_color.dart';
import 'package:fit_notes/services/calculation_service.dart';
import 'package:fit_notes/ui/app.dart';
import 'package:fit_notes/ui/app_controller.dart';
import 'package:fit_notes/ui/app_theme.dart';

import 'test_support.dart';

class UnspecifiedInput implements CalculationInput {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // Host visual QA only: this Windows font is never bundled in the APK.
    final systemFont = File(r'C:\Windows\Fonts\msyh.ttc');
    if (systemFont.existsSync()) {
      final bytes = await systemFont.readAsBytes();
      final loader = FontLoader('Roboto')
        ..addFont(Future.value(bytes.buffer.asByteData()));
      await loader.load();
    }
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  Future<AppController> start(
    WidgetTester tester, {
    MemoryLanguageStore? languages,
    MemoryAccentStore? accents,
    MemoryThemeModeStore? themes,
    MemoryNutritionConfigStore? nutritionConfigs,
    MemoryRecordStore? records,
    Locale system = const Locale('zh', 'CN'),
    double scale = 1,
    Size size = const Size(390, 844),
    GlobalKey? imageKey,
    DateTime Function()? now,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.localesTestValue = [system];
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearLocalesTestValue();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final controller = AppController(
      languageStore: languages ?? MemoryLanguageStore(),
      accentStore: accents ?? MemoryAccentStore(),
      themeModeStore: themes ?? MemoryThemeModeStore(),
      nutritionConfigStore: nutritionConfigs ?? MemoryNutritionConfigStore(),
      records: records ?? MemoryRecordStore(),
      now: now,
    );
    await controller.initialize();
    await tester.pumpWidget(
      RepaintBoundary(
        key: imageKey,
        child: FitNotesApp(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    addTearDown(controller.dispose);
    return controller;
  }

  Future<void> snapshot(WidgetTester tester, GlobalKey key, String name) async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('build/qa/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      final scrollable = find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first;
      tester.state<ScrollableState>(scrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(finder, 250, scrollable: scrollable);
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'five pages navigate; Chinese follows Android; captures host UI',
    (tester) async {
      final key = GlobalKey();
      await start(tester, imageKey: key);
      expect(find.text('每天一小步'), findsOneWidget);
      await snapshot(tester, key, 'home_zh');
      await tester.tap(find.byKey(const ValueKey('nav_1')));
      await tester.pumpAndSettle();
      expect(find.text('还没有训练计划'), findsOneWidget);
      expect(find.text('创建计划'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('nav_2')));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('早饭'));
      expect(find.text('早饭'), findsOneWidget);
      await reveal(tester, find.text('练前餐'));
      expect(find.text('练前餐'), findsOneWidget);
      await snapshot(tester, key, 'diet_zh');
      await tester.tap(find.byKey(const ValueKey('nav_3')));
      await tester.pumpAndSettle();
      expect(find.byType(TableCalendar<CheckIn>), findsOneWidget);
      await snapshot(tester, key, 'calendar_zh');
      await tester.tap(find.byKey(const ValueKey('nav_4')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('language_selector')), findsOneWidget);
      expect(find.byKey(const ValueKey('theme_mode_selector')), findsOneWidget);
      await snapshot(tester, key, 'settings_zh');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'language selection survives new controller; system choice follows changes',
    (tester) async {
      final languages = MemoryLanguageStore();
      final controller = await start(tester, languages: languages);
      await tester.tap(find.byKey(const ValueKey('nav_4')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('language_selector')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English').last);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);
      expect(languages.mode, LanguageMode.en);
      final restarted = AppController(
        languageStore: languages,
        accentStore: MemoryAccentStore(),
        records: MemoryRecordStore(),
      );
      await restarted.initialize();
      expect(restarted.locale, const Locale('en'));
      restarted.dispose();
      tester.platformDispatcher.localesTestValue = [const Locale('zh', 'TW')];
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);
      await controller.setLanguage(LanguageMode.system);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, '设置'), findsOneWidget);
      tester.platformDispatcher.localesTestValue = [const Locale('fr', 'FR')];
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);
    },
  );

  testWidgets('weight validation, successful save and home refresh', (
    tester,
  ) async {
    final records = MemoryRecordStore();
    await start(tester, records: records);
    await reveal(tester, find.byKey(const ValueKey('home_weight')));
    await tester.tap(find.byKey(const ValueKey('home_weight')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('record_weight')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('weight_input')), '-1');
    await tester.tap(find.byKey(const ValueKey('save_weight')));
    await tester.pumpAndSettle();
    expect(find.text('请输入大于 0 的有效体重'), findsOneWidget);
    expect(records.weights, isEmpty);
    await tester.enterText(find.byKey(const ValueKey('weight_input')), '65,5');
    await tester.tap(find.byKey(const ValueKey('save_weight')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(records.weights.values.single.kilograms, 65.5);
    await tester.tap(find.byKey(const ValueKey('nav_0')));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('65.5 千克'));
    expect(find.text('65.5 千克'), findsOneWidget);
  });

  Future<void> createPlan(WidgetTester tester, String name) async {
    await tester.tap(find.byKey(const ValueKey('create_plan')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('plan_name')), name);
    await tester.tap(find.byKey(const ValueKey('submit_plan')));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'plans create, rename, switch, cancel deletion and delete to empty',
    (tester) async {
      final records = MemoryRecordStore();
      final key = GlobalKey();
      final controller = await start(tester, records: records, imageKey: key);
      await tester.tap(find.byKey(const ValueKey('nav_1')));
      await tester.pumpAndSettle();
      await createPlan(tester, '  力量训练  ');
      final firstId = controller.activePlan!.id;
      expect(find.text('力量训练'), findsOneWidget);
      await createPlan(tester, '周末 Plan');
      final secondId = controller.plans.last.id;
      expect(controller.activePlan!.id, firstId);
      await tester.tap(find.byKey(ValueKey('rename_$secondId')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('plan_name')), '周末全身');
      await tester.tap(find.byKey(const ValueKey('submit_plan')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('activate_$secondId')));
      await tester.pumpAndSettle();
      expect(controller.activePlan!.name, '周末全身');
      await snapshot(tester, key, 'plans_zh');
      final restarted = AppController(
        languageStore: MemoryLanguageStore(),
        accentStore: MemoryAccentStore(),
        records: records,
      );
      await restarted.initialize();
      expect(restarted.activePlan!.id, secondId);
      restarted.dispose();
      await controller.setLanguage(LanguageMode.en);
      await tester.pumpAndSettle();
      expect(find.text('周末全身'), findsOneWidget);
      expect(find.text('Current plan'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('delete_$secondId')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('cancel_plan')));
      await tester.pumpAndSettle();
      expect(controller.plans, hasLength(2));
      await tester.tap(find.byKey(ValueKey('delete_$secondId')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('submit_plan')));
      await tester.pumpAndSettle();
      expect(controller.activePlan!.id, firstId);
      await tester.tap(find.byKey(ValueKey('delete_$firstId')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('submit_plan')));
      await tester.pumpAndSettle();
      expect(find.text('No training plans yet'), findsOneWidget);
      expect(controller.activePlan, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'invalid plan names, storage failures and retry preserve user input',
    (tester) async {
      final records = MemoryRecordStore();
      final controller = await start(tester, records: records);
      await tester.tap(find.byKey(const ValueKey('nav_1')));
      await tester.pumpAndSettle();
      await createPlan(tester, '   ');
      expect(find.text('请输入 1 至 60 个字符的名称。'), findsOneWidget);
      expect(controller.plans, isEmpty);
      records.failPlans = true;
      await tester.enterText(find.byKey(const ValueKey('plan_name')), '保留输入');
      await tester.tap(find.byKey(const ValueKey('submit_plan')));
      await tester.pumpAndSettle();
      expect(find.text('计划修改失败，请重试。原有计划保留。'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('plan_name')))
            .controller!
            .text,
        '保留输入',
      );
      expect(controller.savingPlan, isFalse);
      records.failPlans = false;
      await tester.tap(find.byKey(const ValueKey('submit_plan')));
      await tester.pumpAndSettle();
      final id = controller.activePlan!.id;
      records.failPlans = true;
      await tester.tap(find.byKey(ValueKey('delete_$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('submit_plan')));
      await tester.pumpAndSettle();
      expect(controller.activePlan!.id, id);
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('cancel_plan')));
      await tester.pumpAndSettle();
      await expectLater(controller.renamePlan(id, '失败名称'), throwsStateError);
      expect(controller.activePlan!.name, '保留输入');
    },
  );

  testWidgets(
    'English plan dialogs and long names fit narrow large-text screens',
    (tester) async {
      final key = GlobalKey();
      final controller = await start(
        tester,
        system: const Locale('en'),
        scale: 1.5,
        size: const Size(360, 800),
        imageKey: key,
      );
      await tester.tap(find.byKey(const ValueKey('nav_1')));
      await tester.pumpAndSettle();
      await createPlan(tester, List.filled(60, 'W').join());
      expect(controller.plans, hasLength(1));
      await snapshot(tester, key, 'plans_en_large');
      await tester.tap(
        find.byKey(ValueKey('rename_${controller.plans.single.id}')),
      );
      await tester.pumpAndSettle();
      await snapshot(tester, key, 'plan_dialog_en_large');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'weekly editing validates training, saves rest and retries failed writes',
    (tester) async {
      final records = MemoryRecordStore();
      final key = GlobalKey();
      final controller = await start(tester, records: records, imageKey: key);
      await controller.createPlan('每周训练');
      await tester.tap(find.byKey(const ValueKey('nav_1')));
      await tester.pumpAndSettle();
      await reveal(tester, find.byKey(const ValueKey('weekday_1')));
      await tester.tap(find.byKey(const ValueKey('weekday_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('kind_training')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save_schedule')));
      await tester.pumpAndSettle();
      expect(find.text('请选择至少一个训练部位。'), findsOneWidget);
      expect(controller.weeklySchedule(1), isNull);
      await reveal(tester, find.byKey(const ValueKey('part_back')));
      await tester.tap(find.byKey(const ValueKey('part_back')));
      await reveal(tester, find.byKey(const ValueKey('time_before_lunch')));
      await tester.tap(find.byKey(const ValueKey('time_before_lunch')));
      await tester.pumpAndSettle();
      await snapshot(tester, key, 'schedule_dialog_zh');
      records.failSave = true;
      await tester.tap(find.byKey(const ValueKey('save_schedule')));
      await tester.pumpAndSettle();
      expect(find.text('保存失败，请重试。原有记录保留。'), findsOneWidget);
      expect(controller.weeklySchedule(1), isNull);
      records.failSave = false;
      await tester.tap(find.byKey(const ValueKey('save_schedule')));
      await tester.pumpAndSettle();
      expect(controller.weeklySchedule(1)!.time, TrainingTime.beforeLunch);
      expect(controller.weeklySchedule(1)!.bodyParts, [BodyPart.back]);
      await snapshot(tester, key, 'weekly_zh');
      await tester.tap(find.byKey(const ValueKey('weekday_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('kind_rest')));
      await tester.tap(find.byKey(const ValueKey('save_schedule')));
      await tester.pumpAndSettle();
      expect(controller.weeklySchedule(1)!.kind, DayKind.rest);
      expect(controller.weeklySchedule(1)!.time, isNull);
      expect(controller.weeklySchedule(1)!.bodyParts, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  for (final language in ['zh', 'en']) {
    testWidgets(
      '$language date overrides restore weekly schedules and fit large text',
      (tester) async {
        final key = GlobalKey();
        final records = MemoryRecordStore();
        final controller = await start(
          tester,
          records: records,
          system: Locale(language),
          scale: 1.5,
          size: const Size(360, 800),
          imageKey: key,
        );
        await controller.createPlan('力量 Plan');
        final firstId = controller.activePlan!.id;
        final today = localDateKey(DateTime.now());
        final weekday = DateTime.now().weekday;
        const training = DaySchedule(
          kind: DayKind.training,
          time: TrainingTime.beforeDinner,
          bodyParts: [BodyPart.chest, BodyPart.upperArms],
        );
        await controller.saveWeeklySchedule(weekday, training);
        await tester.tap(find.byKey(const ValueKey('nav_1')));
        await tester.pumpAndSettle();
        await reveal(tester, find.byKey(ValueKey('weekday_$weekday')));
        await snapshot(tester, key, 'weekly_${language}_large');
        await tester.tap(find.byKey(ValueKey('weekday_$weekday')));
        await tester.pumpAndSettle();
        await snapshot(tester, key, 'schedule_dialog_${language}_large');
        await reveal(tester, find.byKey(const ValueKey('part_waist')));
        await tester.tap(find.byKey(const ValueKey('part_waist')));
        await tester.tap(find.byKey(const ValueKey('cancel_schedule')));
        await tester.pumpAndSettle();
        expect(
          controller.weeklySchedule(weekday)!.bodyParts,
          training.bodyParts,
        );
        await tester.tap(find.byKey(const ValueKey('nav_3')));
        await tester.pumpAndSettle();
        await reveal(tester, find.byKey(const ValueKey('edit_date_schedule')));
        await tester.tap(find.byKey(const ValueKey('edit_date_schedule')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('kind_rest')));
        await tester.tap(find.byKey(const ValueKey('save_schedule')));
        await tester.pumpAndSettle();
        expect(controller.scheduleForDate(today)!.kind, DayKind.rest);
        expect(controller.weeklySchedule(weekday)!.kind, DayKind.training);
        await reveal(tester, find.byKey(const ValueKey('restore_schedule')));
        await snapshot(tester, key, 'date_override_${language}_large');
        final restarted = AppController(
          languageStore: MemoryLanguageStore(),
          accentStore: MemoryAccentStore(),
          records: records,
        );
        await restarted.initialize();
        expect(
          restarted.weeklySchedule(weekday)!.time,
          TrainingTime.beforeDinner,
        );
        expect(restarted.hasOverride(today), isTrue);
        restarted.dispose();
        await controller.createPlan('Other');
        await controller.activatePlan(controller.plans.last.id);
        expect(controller.weeklySchedule(weekday), isNull);
        expect(controller.scheduleForDate(today)!.kind, DayKind.rest);
        await controller.activatePlan(firstId);
        records.failSave = true;
        await expectLater(
          controller.restoreDateSchedule(today),
          throwsStateError,
        );
        expect(controller.hasOverride(today), isTrue);
        records.failSave = false;
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('restore_schedule')));
        await tester.pumpAndSettle();
        expect(controller.hasOverride(today), isFalse);
        expect(
          controller.scheduleForDate(today)!.time,
          TrainingTime.beforeDinner,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('accent hex edits preview, save and persist locally', (
    tester,
  ) async {
    final accents = MemoryAccentStore();
    final controller = await start(tester, accents: accents);
    await tester.tap(find.byKey(const ValueKey('nav_4')));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('edit_accent')));
    expect(find.text('强调色'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('edit_accent')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('accent_hex')), '#FF0000');
    await tester.pumpAndSettle();
    expect(find.text('红色: 255'), findsOneWidget);
    expect(find.text('绿色: 0'), findsOneWidget);
    expect(find.text('蓝色: 0'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('save_accent')));
    await tester.pumpAndSettle();
    expect(controller.accentColor.hex, '#FF0000');
    expect(accents.color.hex, '#FF0000');

    final restarted = AppController(
      languageStore: MemoryLanguageStore(),
      accentStore: accents,
      records: MemoryRecordStore(),
    );
    await restarted.initialize();
    expect(restarted.accentColor.hex, '#FF0000');
    restarted.dispose();

    await tester.tap(find.byKey(const ValueKey('edit_accent')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('accent_hex')), 'red');
    await tester.pumpAndSettle();
    expect(find.text('请输入六位十六进制颜色，例如 #166A58。'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
  });

  testWidgets('training and rest check-ins keep immutable snapshots', (
    tester,
  ) async {
    final records = MemoryRecordStore();
    final clock = DateTime(2026, 10, 12, 9);
    final controller = await start(tester, records: records, now: () => clock);
    await controller.createPlan('每日计划');
    const training = DaySchedule(
      kind: DayKind.training,
      time: TrainingTime.afterBreakfast,
      bodyParts: [BodyPart.chest],
    );
    const rest = DaySchedule(kind: DayKind.rest);
    await controller.saveWeeklySchedule(clock.weekday, training);
    await tester.tap(find.byKey(const ValueKey('nav_3')));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('complete_checkin')));
    await tester.tap(find.byKey(const ValueKey('complete_checkin')));
    await tester.pumpAndSettle();
    expect(controller.checkInFor('2026-10-12')!.kind, DayKind.training);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('selected_checkin'))).data,
      contains('胸'),
    );
    await reveal(tester, find.byType(TableCalendar<CheckIn>));
    expect(
      find.byKey(const ValueKey('checkin_marker_2026-10-12')),
      findsOneWidget,
    );

    await controller.saveDateSchedule('2026-10-12', rest);
    await tester.pumpAndSettle();
    expect(controller.checkInFor('2026-10-12')!.bodyParts, [BodyPart.chest]);
    await reveal(tester, find.byKey(const ValueKey('remove_checkin')));
    await tester.tap(find.byKey(const ValueKey('remove_checkin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm_remove_checkin')));
    await tester.pumpAndSettle();
    expect(controller.checkInFor('2026-10-12'), isNull);
    await reveal(tester, find.byKey(const ValueKey('complete_checkin')));
    await tester.tap(find.byKey(const ValueKey('complete_checkin')));
    await tester.pumpAndSettle();
    expect(controller.checkInFor('2026-10-12')!.kind, DayKind.rest);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('selected_checkin'))).data,
      '已记录休息',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('future and unset dates cannot be checked in', (tester) async {
    final clock = DateTime(2026, 10, 12, 9);
    final controller = await start(tester, now: () => clock);
    await expectLater(
      controller.completeDate('2026-10-13'),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      controller.completeDate('2026-10-12'),
      throwsA(isA<StateError>()),
    );
    await tester.tap(find.byKey(const ValueKey('nav_3')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('complete_checkin')), findsNothing);
    final calendar = tester.widget<TableCalendar<CheckIn>>(
      find.byType(TableCalendar<CheckIn>),
    );
    calendar.onDaySelected!(DateTime(2026, 10, 13), DateTime(2026, 10, 13));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('complete_checkin')), findsNothing);
    expect(find.text('未来日期可安排训练，到了当天再打卡。'), findsOneWidget);
  });

  for (final language in ['zh', 'en']) {
    testWidgets(
      '$language check-in failures, history and removal fit large text',
      (tester) async {
        final records = MemoryRecordStore();
        final key = GlobalKey();
        final clock = DateTime(2026, 10, 12, 9);
        final controller = await start(
          tester,
          records: records,
          now: () => clock,
          system: Locale(language),
          scale: 1.5,
          size: const Size(360, 800),
          imageKey: key,
        );
        await controller.saveDateSchedule(
          '2026-10-11',
          const DaySchedule(
            kind: DayKind.training,
            time: TrainingTime.beforeDinner,
            bodyParts: [BodyPart.back, BodyPart.upperArms],
          ),
        );
        await controller.completeDate('2026-10-11');
        await controller.saveDateSchedule(
          '2026-10-12',
          const DaySchedule(kind: DayKind.rest),
        );
        await tester.tap(find.byKey(const ValueKey('nav_3')));
        await tester.pumpAndSettle();
        await snapshot(tester, key, 'checkin_calendar_${language}_large');
        await reveal(tester, find.byKey(const ValueKey('complete_checkin')));
        records.failSave = true;
        await tester.tap(find.byKey(const ValueKey('complete_checkin')));
        await tester.pumpAndSettle();
        expect(controller.checkInFor('2026-10-12'), isNull);
        expect(controller.savingCheckIn, isFalse);
        records.failSave = false;
        ScaffoldMessenger.of(
          tester.element(find.byKey(const ValueKey('complete_checkin'))),
        ).removeCurrentSnackBar();
        await tester.tap(find.byKey(const ValueKey('complete_checkin')));
        await tester.pumpAndSettle();
        await reveal(tester, find.byKey(const ValueKey('selected_checkin')));
        await snapshot(tester, key, 'checkin_detail_${language}_large');
        await reveal(tester, find.byKey(const ValueKey('history_2026-10-11')));
        await snapshot(tester, key, 'checkin_history_${language}_large');
        await tester.tap(find.byKey(const ValueKey('history_2026-10-11')));
        await tester.pumpAndSettle();
        await reveal(tester, find.byKey(const ValueKey('selected_checkin')));
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('selected_checkin')))
              .data,
          contains(language == 'zh' ? '背部' : 'Back'),
        );
        await reveal(tester, find.byKey(const ValueKey('remove_checkin')));
        await tester.tap(find.byKey(const ValueKey('remove_checkin')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(language == 'zh' ? '取消' : 'Cancel'));
        await tester.pumpAndSettle();
        expect(controller.checkInFor('2026-10-11'), isNotNull);
        records.failSave = true;
        await tester.tap(find.byKey(const ValueKey('remove_checkin')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('confirm_remove_checkin')));
        await tester.pumpAndSettle();
        expect(controller.checkInFor('2026-10-11'), isNotNull);
        records.failSave = false;
        await tester.tap(find.byKey(const ValueKey('remove_checkin')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('confirm_remove_checkin')));
        await tester.pumpAndSettle();
        expect(controller.checkInFor('2026-10-11'), isNull);
        expect(controller.scheduleForDate('2026-10-11'), isNotNull);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('save failures retain the input and prior language', (
    tester,
  ) async {
    final records = MemoryRecordStore()..failSave = true;
    final languages = MemoryLanguageStore()..failWrite = true;
    final controller = await start(
      tester,
      records: records,
      languages: languages,
    );
    await tester.tap(find.byKey(const ValueKey('nav_2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('record_weight')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('weight_input')), '66');
    await tester.tap(find.byKey(const ValueKey('save_weight')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('保存失败，请重试。原有记录保留。'), findsOneWidget);
    expect(records.weights, isEmpty);
    await expectLater(
      controller.setLanguage(LanguageMode.en),
      throwsStateError,
    );
    expect(controller.languageMode, LanguageMode.system);
    expect(controller.savingLanguage, isFalse);
  });

  testWidgets(
    'English fallback and large text remain usable on narrow screens',
    (tester) async {
      final key = GlobalKey();
      await start(
        tester,
        system: const Locale('de'),
        scale: 1.5,
        size: const Size(360, 800),
        imageKey: key,
      );
      expect(find.text('One day at a time'), findsOneWidget);
      for (var index = 0; index < 5; index++) {
        await tester.tap(find.byKey(ValueKey('nav_$index')));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'English page $index at 150% text',
        );
      }
      await snapshot(tester, key, 'settings_en_large');
    },
  );

  testWidgets('startup storage failure is localized and retry recovers', (
    tester,
  ) async {
    final records = MemoryRecordStore()..failInitialize = true;
    final controller = await start(tester, records: records);
    expect(find.text('无法打开本地存储'), findsOneWidget);
    records.failInitialize = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(controller.ready, isTrue);
    expect(find.text('每天一小步'), findsOneWidget);
  });

  test('calculation stays unavailable and never invents targets', () async {
    const service = PendingCalculationService();
    expect(service.isAvailable, isFalse);
    await expectLater(
      service.calculate(UnspecifiedInput(), TrainingTime.beforeLunch),
      throwsA(isA<CalculationNotConfigured>()),
    );
  });

  test('accent contrast helper chooses readable foregrounds', () {
    expect(textOnAccent(const Color(0xFFFFFFFF)), Colors.black);
    expect(textOnAccent(const Color(0xFF000000)), Colors.white);
    expect(contrastRatio(Colors.black, Colors.white), greaterThanOrEqualTo(21));
    expect(AccentColor.parse('#12aBcD')!.hex, '#12ABCD');
    expect(AccentColor.parse('#12ABC'), isNull);
  });

  testWidgets(
    'home dashboard recalculates four-meal targets, supports formula edit and quick check-in',
    (tester) async {
      final records = MemoryRecordStore();
      final configs = MemoryNutritionConfigStore();
      final clock = DateTime(2026, 10, 12, 8, 30);
      final key = GlobalKey();
      final controller = await start(
        tester,
        records: records,
        nutritionConfigs: configs,
        now: () => clock,
        imageKey: key,
      );
      await controller.saveWeight(
        const WeightEntry(date: '2026-10-12', kilograms: 70),
      );
      await controller.saveDateSchedule(
        '2026-10-12',
        const DaySchedule(
          kind: DayKind.training,
          time: TrainingTime.beforeLunch,
          bodyParts: [BodyPart.chest],
        ),
      );
      await tester.pumpAndSettle();

      // Home displays today's schedule even without an active plan, plus targets.
      await reveal(tester, find.byKey(const ValueKey('home_nutrition_card')));
      expect(find.text('碳水 210g · 蛋白质 140g · 脂肪 56g'), findsOneWidget);
      expect(find.text('碳水 52.5g · 蛋白质 35g · 脂肪 16.8g'), findsOneWidget);
      await snapshot(tester, key, 'home_nutrition_zh');

      // Quick check-in directly from Home.
      await reveal(tester, find.byKey(const ValueKey('home_complete_checkin')));
      await tester.tap(find.byKey(const ValueKey('home_complete_checkin')));
      await tester.pumpAndSettle();
      expect(controller.checkInFor('2026-10-12')!.kind, DayKind.training);

      // Edit formula training carbs from 3 to 4 g/kg and verify live recalculation.
      await reveal(tester, find.byKey(const ValueKey('home_edit_formula')));
      await tester.tap(find.byKey(const ValueKey('home_edit_formula')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('rate_training_carbs')),
        '4',
      );
      await tester.tap(find.byKey(const ValueKey('save_nutrition_config')));
      await tester.pumpAndSettle();
      expect(configs.config.trainingRates.carbsPerKg, 4.0);
      expect(find.text('碳水 280g · 蛋白质 140g · 脂肪 56g'), findsOneWidget);

      // Switch today to rest day from Home and verify live recalculation.
      await reveal(tester, find.byKey(const ValueKey('home_edit_schedule')));
      await tester.tap(find.byKey(const ValueKey('home_edit_schedule')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('kind_rest')));
      await tester.tap(find.byKey(const ValueKey('save_schedule')));
      await tester.pumpAndSettle();
      expect(find.text('碳水 140g · 蛋白质 140g · 脂肪 63g'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final language in ['zh', 'en']) {
    testWidgets(
      '$language diet meal logging, quick-target fill and formula dialog fit large text',
      (tester) async {
        final records = MemoryRecordStore();
        final configs = MemoryNutritionConfigStore();
        final clock = DateTime(2026, 10, 12, 12);
        final key = GlobalKey();
        final controller = await start(
          tester,
          records: records,
          nutritionConfigs: configs,
          now: () => clock,
          system: Locale(language),
          scale: 1.5,
          size: const Size(360, 800),
          imageKey: key,
        );
        await controller.saveWeight(
          const WeightEntry(date: '2026-10-12', kilograms: 70),
        );
        await controller.saveDateSchedule(
          '2026-10-12',
          const DaySchedule(
            kind: DayKind.training,
            time: TrainingTime.beforeLunch,
            bodyParts: [BodyPart.back],
          ),
        );
        await tester.tap(find.byKey(const ValueKey('nav_2')));
        await tester.pumpAndSettle();

        // Quick-log breakfast as target.
        await reveal(tester, find.byKey(const ValueKey('quick_log_breakfast')));
        await tester.tap(find.byKey(const ValueKey('quick_log_breakfast')));
        await tester.pumpAndSettle();
        expect(
          controller.mealsForDateAndType('2026-10-12', MealType.breakfast),
          hasLength(1),
        );
        await snapshot(tester, key, 'diet_meals_${language}_large');

        // Manually add a post-workout meal via dialog.
        await reveal(
          tester,
          find.byKey(const ValueKey('add_meal_post_workout')),
        );
        await tester.tap(find.byKey(const ValueKey('add_meal_post_workout')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('fill_meal_target')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('meal_food_name')),
          'Chicken rice',
        );
        await tester.tap(find.byKey(const ValueKey('save_meal')));
        await tester.pumpAndSettle();
        expect(
          controller.mealsForDateAndType('2026-10-12', MealType.postWorkout),
          hasLength(1),
        );

        // Delete the added meal entry.
        final postId = controller
            .mealsForDateAndType('2026-10-12', MealType.postWorkout)
            .single
            .id;
        await reveal(tester, find.byKey(ValueKey('delete_meal_$postId')));
        await tester.tap(find.byKey(ValueKey('delete_meal_$postId')));
        await tester.pumpAndSettle();
        expect(
          controller.mealsForDateAndType('2026-10-12', MealType.postWorkout),
          isEmpty,
        );

        // Open formula dialog and verify split validation on narrow large-text screen.
        await reveal(
          tester,
          find.byKey(const ValueKey('edit_nutrition_config')),
        );
        await tester.tap(find.byKey(const ValueKey('edit_nutrition_config')));
        await tester.pumpAndSettle();
        await snapshot(tester, key, 'formula_dialog_${language}_large');
        await tester.enterText(
          find.byKey(const ValueKey('split_breakfast_carbs')),
          '99',
        );
        await tester.tap(find.byKey(const ValueKey('save_nutrition_config')));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const ValueKey('reset_nutrition_config')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('reset_nutrition_config')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('cancel_nutrition_config')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'home quick slot switcher, weight trend sparkline, streaks and preset swatches work',
    (tester) async {
      final records = MemoryRecordStore();
      final accents = MemoryAccentStore();
      final clock = DateTime(2026, 10, 12, 9);
      final key = GlobalKey();
      final controller = await start(
        tester,
        records: records,
        accents: accents,
        now: () => clock,
        imageKey: key,
      );
      await controller.saveWeight(
        const WeightEntry(date: '2026-10-10', kilograms: 70.8),
      );
      await controller.saveWeight(
        const WeightEntry(date: '2026-10-11', kilograms: 70.4),
      );
      await controller.saveWeight(
        const WeightEntry(date: '2026-10-12', kilograms: 70.0),
      );
      await controller.createPlan('推拉腿');
      await controller.saveWeeklySchedule(
        clock.weekday,
        const DaySchedule(
          kind: DayKind.training,
          time: TrainingTime.beforeLunch,
          bodyParts: [BodyPart.chest, BodyPart.upperArms],
        ),
      );
      await controller.saveDateSchedule(
        '2026-10-11',
        const DaySchedule(kind: DayKind.rest),
      );
      await controller.completeDate('2026-10-11');
      await controller.completeDate('2026-10-12');
      await controller.saveMeal(
        const MealEntry(
          id: '',
          date: '2026-10-12',
          type: MealType.breakfast,
          foodName: '燕麦鸡蛋',
          carbsG: 52.5,
          proteinG: 35,
          fatG: 16.8,
        ),
      );
      await tester.pumpAndSettle();

      // Streak pill and Hero card render cleanly.
      expect(find.byKey(const ValueKey('home_streak_pill')), findsOneWidget);
      expect(controller.currentStreak, 2);
      expect(controller.latestWeightDelta, closeTo(-0.4, 0.001));
      await snapshot(tester, key, 'home_polished_zh');

      // Quick one-tap switch from beforeLunch to afterBreakfast keeps body parts.
      await reveal(
        tester,
        find.byKey(const ValueKey('home_slot_after_breakfast')),
      );
      await tester.tap(find.byKey(const ValueKey('home_slot_after_breakfast')));
      await tester.pumpAndSettle();
      expect(
        controller.scheduleForDate('2026-10-12')!.time,
        TrainingTime.afterBreakfast,
      );
      expect(controller.hasOverride('2026-10-12'), isTrue);

      // Quick one-tap switch to rest recalculates targets immediately.
      await tester.tap(find.byKey(const ValueKey('home_slot_rest')));
      await tester.pumpAndSettle();
      expect(controller.scheduleForDate('2026-10-12')!.kind, DayKind.rest);

      // Restore weekly schedule right from Home.
      await reveal(tester, find.byKey(const ValueKey('home_restore_today')));
      await tester.tap(find.byKey(const ValueKey('home_restore_today')));
      await tester.pumpAndSettle();
      expect(controller.hasOverride('2026-10-12'), isFalse);

      // Check Diet polished layout with weight sparkline and calorie ring.
      await tester.tap(find.byKey(const ValueKey('nav_2')));
      await tester.pumpAndSettle();
      await snapshot(tester, key, 'diet_polished_zh');

      // Check Plans 7-day mini strip and Calendar monthly summary pills.
      await tester.tap(find.byKey(const ValueKey('nav_1')));
      await tester.pumpAndSettle();
      await reveal(tester, find.byKey(const ValueKey('week_pill_1')));
      expect(find.byKey(const ValueKey('week_pill_1')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('nav_3')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('calendar_month_training')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('calendar_month_rest')), findsOneWidget);

      // Check curated accent preset swatch selection in Settings.
      await tester.tap(find.byKey(const ValueKey('nav_4')));
      await tester.pumpAndSettle();
      await reveal(tester, find.byKey(const ValueKey('edit_accent')));
      await tester.tap(find.byKey(const ValueKey('edit_accent')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('swatch_#0B63CE')));
      await tester.pumpAndSettle();
      await snapshot(tester, key, 'accent_dialog_zh');
      await tester.tap(find.byKey(const ValueKey('save_accent')));
      await tester.pumpAndSettle();
      expect(controller.accentColor.hex, '#0B63CE');
      expect(accents.color.hex, '#0B63CE');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'dark mode persists, maintains WCAG contrast and renders dark QA screenshots',
    (tester) async {
      final records = MemoryRecordStore();
      final themes = MemoryThemeModeStore();
      final clock = DateTime(2026, 10, 12, 20);
      final key = GlobalKey();
      final controller = await start(
        tester,
        records: records,
        themes: themes,
        now: () => clock,
        imageKey: key,
      );
      await controller.saveWeight(
        const WeightEntry(date: '2026-10-10', kilograms: 70.6),
      );
      await controller.saveWeight(
        const WeightEntry(date: '2026-10-12', kilograms: 70.0),
      );
      await controller.createPlan('晚间训练');
      await controller.saveWeeklySchedule(
        clock.weekday,
        const DaySchedule(
          kind: DayKind.training,
          time: TrainingTime.afterDinner,
          bodyParts: [BodyPart.back, BodyPart.shoulders],
        ),
      );
      await controller.saveMeal(
        const MealEntry(
          id: '',
          date: '2026-10-12',
          type: MealType.breakfast,
          foodName: '牛奶燕麦',
          carbsG: 50,
          proteinG: 30,
          fatG: 12,
        ),
      );
      await tester.pumpAndSettle();

      // Toggle dark mode from AppBar and persist.
      await tester.tap(find.byKey(const ValueKey('appbar_theme_toggle')));
      await tester.pumpAndSettle();
      expect(controller.themeMode, ThemeMode.dark);
      expect(themes.mode, ThemeMode.dark);
      await snapshot(tester, key, 'home_dark_zh');

      await tester.tap(find.byKey(const ValueKey('nav_2')));
      await tester.pumpAndSettle();
      await snapshot(tester, key, 'diet_dark_zh');

      await tester.tap(find.byKey(const ValueKey('nav_4')));
      await tester.pumpAndSettle();
      await snapshot(tester, key, 'settings_dark_zh');

      final restarted = AppController(
        languageStore: MemoryLanguageStore(),
        accentStore: MemoryAccentStore(),
        themeModeStore: themes,
        records: records,
      );
      await restarted.initialize();
      expect(restarted.themeMode, ThemeMode.dark);
      restarted.dispose();

      // Verify WCAG AA contrast on light & dark palettes + readableAccent on dark.
      expect(
        contrastRatio(
          AppSurfacePalette.light.carbsOnSoft,
          AppSurfacePalette.light.carbsSoft,
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(
          AppSurfacePalette.light.restOnSoft,
          AppSurfacePalette.light.restSoft,
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(
          readableAccent(const Color(0xFF166A58), AppSurfacePalette.dark.card),
          AppSurfacePalette.dark.card,
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'copy yesterday meals with undo, frequent food chips, swipe undo and weight upper bound',
    (tester) async {
      final records = MemoryRecordStore();
      final clock = DateTime(2026, 10, 12, 10);
      final key = GlobalKey();
      final controller = await start(
        tester,
        records: records,
        now: () => clock,
        imageKey: key,
      );
      await controller.saveWeight(
        const WeightEntry(date: '2026-10-12', kilograms: 70),
      );
      await controller.saveDateSchedule(
        '2026-10-12',
        const DaySchedule(
          kind: DayKind.training,
          time: TrainingTime.beforeLunch,
          bodyParts: [BodyPart.chest],
        ),
      );
      // Seed yesterday's meal so Copy Yesterday and Frequent Foods both activate.
      await controller.saveMeal(
        const MealEntry(
          id: '',
          date: '2026-10-11',
          type: MealType.breakfast,
          foodName: '黑米粥鸡蛋白',
          carbsG: 48,
          proteinG: 28,
          fatG: 5,
        ),
      );
      await tester.pumpAndSettle();

      // Test weight upper bound validation (> 500 kg rejected).
      await reveal(tester, find.byKey(const ValueKey('home_quick_weight')));
      await tester.tap(find.byKey(const ValueKey('home_quick_weight')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('weight_input')), '501');
      await tester.tap(find.byKey(const ValueKey('save_weight')));
      await tester.pumpAndSettle();
      expect(find.text('请输入 0 到 500 千克之间的有效体重'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      // Navigate to Diet and Copy Yesterday's Meals, then Undo, then Copy again.
      await tester.tap(find.byKey(const ValueKey('nav_2')));
      await tester.pumpAndSettle();
      await reveal(tester, find.byKey(const ValueKey('copy_yesterday_meals')));
      await tester.tap(find.byKey(const ValueKey('copy_yesterday_meals')));
      await tester.pumpAndSettle();
      expect(controller.mealsForDate('2026-10-12'), hasLength(1));

      await tester.tap(find.text('撤销'));
      await tester.pumpAndSettle();
      expect(controller.mealsForDate('2026-10-12'), isEmpty);

      // Open MealDialog directly from Home and pick Frequent Food chip.
      await tester.tap(find.byKey(const ValueKey('nav_0')));
      await tester.pumpAndSettle();
      await reveal(tester, find.byKey(const ValueKey('home_meal_breakfast')));
      await tester.tap(find.byKey(const ValueKey('home_meal_breakfast')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('frequent_food_0')), findsOneWidget);
      expect(find.byKey(const ValueKey('meal_live_preview')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('frequent_food_0')));
      await tester.pumpAndSettle();
      await snapshot(tester, key, 'meal_dialog_zh');
      await tester.tap(find.byKey(const ValueKey('save_meal')));
      await tester.pumpAndSettle();
      expect(
        controller.mealsForDateAndType('2026-10-12', MealType.breakfast),
        hasLength(1),
      );

      // Delete meal on Diet and verify Undo restores it.
      await tester.tap(find.byKey(const ValueKey('nav_2')));
      await tester.pumpAndSettle();
      final id = controller.mealsForDate('2026-10-12').single.id;
      await reveal(tester, find.byKey(ValueKey('delete_meal_$id')));
      await tester.tap(find.byKey(ValueKey('delete_meal_$id')));
      await tester.pumpAndSettle();
      expect(controller.mealsForDate('2026-10-12'), isEmpty);
      await tester.tap(find.text('撤销'));
      await tester.pumpAndSettle();
      expect(controller.mealsForDate('2026-10-12'), hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'weekly 7-day chart, plan templates, meal portion scaling, tab preservation and offline backup restore',
    (tester) async {
      final records = MemoryRecordStore();
      final themes = MemoryThemeModeStore();
      final accents = MemoryAccentStore();
      final clock = DateTime(2026, 10, 12, 10);
      final key = GlobalKey();
      final controller = await start(
        tester,
        records: records,
        themes: themes,
        accents: accents,
        now: () => clock,
        imageKey: key,
      );
      await controller.saveWeight(
        const WeightEntry(date: '2026-10-10', kilograms: 70.6),
      );
      await controller.saveWeight(
        const WeightEntry(date: '2026-10-12', kilograms: 70.0),
      );
      await controller.createPlan('系统计划');

      // Apply 1-tap PPL weekly template on Plans page.
      await tester.tap(find.byKey(const ValueKey('nav_1')));
      await tester.pumpAndSettle();
      await reveal(tester, find.byKey(const ValueKey('template_ppl')));
      await tester.tap(find.byKey(const ValueKey('template_ppl')));
      await tester.pumpAndSettle();
      expect(controller.weeklySchedule(1)!.kind, DayKind.training);
      expect(controller.weeklySchedule(7)!.kind, DayKind.rest);
      await snapshot(tester, key, 'plans_templates_zh');

      // Verify portion scaling chips inside MealDialog (x1.5) from Home.
      await tester.tap(find.byKey(const ValueKey('nav_0')));
      await tester.pumpAndSettle();
      await reveal(tester, find.byKey(const ValueKey('home_meal_breakfast')));
      await tester.tap(find.byKey(const ValueKey('home_meal_breakfast')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('meal_food_name')),
        '鸡胸米饭',
      );
      await tester.enterText(find.byKey(const ValueKey('meal_carbs')), '40');
      await tester.enterText(find.byKey(const ValueKey('meal_protein')), '30');
      await tester.enterText(find.byKey(const ValueKey('meal_fat')), '10');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('scale_meal_1.5')));
      await tester.tap(find.byKey(const ValueKey('scale_meal_1.5')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save_meal')));
      await tester.pumpAndSettle();
      final savedMeal = controller.mealsForDate('2026-10-12').single;
      expect(savedMeal.carbsG, 60);
      expect(savedMeal.proteinG, 45);
      expect(savedMeal.fatG, 15);

      // Seed another day in the last 7 days so WeeklyCaloriesChart shows bars.
      await controller.saveMeal(
        const MealEntry(
          id: '',
          date: '2026-10-10',
          type: MealType.postWorkout,
          foodName: '牛肉面',
          carbsG: 90,
          proteinG: 40,
          fatG: 16,
        ),
      );
      await controller.completeDate('2026-10-12');

      // Verify tab state preservation on DietPage (switch to prev day, switch tab, return).
      await tester.tap(find.byKey(const ValueKey('nav_2')));
      await tester.pumpAndSettle();
      await reveal(tester, find.byKey(const ValueKey('diet_prev_day')));
      await tester.tap(find.byKey(const ValueKey('diet_prev_day')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('diet_today_button')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('nav_0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nav_2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('diet_today_button')), findsOneWidget);

      // Check 7-day WeeklyCaloriesChart on Calendar page and tap another day bar.
      await tester.tap(find.byKey(const ValueKey('nav_3')));
      await tester.pumpAndSettle();
      await reveal(tester, find.byKey(const ValueKey('weekly_insights_card')));
      expect(find.byKey(const ValueKey('weekly_bar_6')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('weekly_bar_4')));
      await tester.pumpAndSettle();
      await snapshot(tester, key, 'calendar_weekly_zh');

      // Test Offline Backup & Restore dialog in Settings.
      final exportedJson = await controller.exportBackupJson();
      await controller.deletePlan(controller.activePlan!.id);
      expect(controller.plans, isEmpty);

      await tester.tap(find.byKey(const ValueKey('nav_4')));
      await tester.pumpAndSettle();
      await reveal(tester, find.byKey(const ValueKey('open_backup_dialog')));
      await tester.tap(find.byKey(const ValueKey('open_backup_dialog')));
      await tester.pumpAndSettle();
      await snapshot(tester, key, 'backup_dialog_zh');

      // Paste invalid JSON first -> rejected cleanly.
      await tester.enterText(
        find.byKey(const ValueKey('backup_json_input')),
        '{broken',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('restore_backup_button')),
      );
      await tester.tap(find.byKey(const ValueKey('restore_backup_button')));
      await tester.pumpAndSettle();
      expect(controller.plans, isEmpty);

      // Paste valid backup JSON -> confirm -> full state restored!
      await tester.enterText(
        find.byKey(const ValueKey('backup_json_input')),
        exportedJson,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('restore_backup_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm_restore_backup')));
      await tester.pumpAndSettle();
      expect(controller.plans, hasLength(1));
      expect(controller.activePlan!.name, '系统计划');
      expect(controller.mealsForDate('2026-10-12'), hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );
}
