import 'package:flutter/widgets.dart';

import '../data/language_store.dart';
import '../data/accent_store.dart';
import '../domain/accent_color.dart';
import '../data/local_record_store.dart';
import '../domain/models.dart';
import '../services/calculation_service.dart';

class AppController extends ChangeNotifier {
  AppController({
    required this.languageStore,
    required this.records,
    required this.accentStore,
    this.calculation = const PendingCalculationService(),
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;
  final DateTime Function() now;
  final LanguageStore languageStore;
  final RecordStore records;
  final AccentStore accentStore;
  AccentColor accentColor = AccentColor.defaultColor;
  bool savingAccent = false;
  final CalculationService calculation;
  LanguageMode languageMode = LanguageMode.system;
  WeightEntry? latest;
  bool ready = false;
  bool loading = false;
  bool startupFailed = false;
  bool savingLanguage = false;
  List<TrainingPlan> _plans = const [];
  List<TrainingPlan> get plans => List.unmodifiable(_plans);
  TrainingPlan? get activePlan =>
      _plans.where((plan) => plan.active).firstOrNull;
  bool savingPlan = false;
  final Map<String, List<PlanDay>> _weekly = {};
  final Map<String, DaySchedule> _overrides = {};
  bool savingSchedule = false;
  bool savingCheckIn = false;
  final Map<String, CheckIn> _checkIns = {};
  CheckIn? checkInFor(String date) => _checkIns[date];
  List<CheckIn> get checkIns => List.unmodifiable(_checkIns.values);
  DaySchedule? weeklySchedule(int weekday) => _weekly[activePlan?.id]
      ?.where((day) => day.weekday == weekday)
      .firstOrNull
      ?.schedule;
  bool hasOverride(String date) => _overrides.containsKey(date);
  DaySchedule? scheduleForDate(String date) =>
      _overrides[date] ?? weeklySchedule(validatedLocalDate(date).weekday);

  Locale? get locale => switch (languageMode) {
    LanguageMode.system => null,
    LanguageMode.zh => const Locale('zh'),
    LanguageMode.en => const Locale('en'),
  };

  Future<void> initialize() async {
    if (loading) return;
    loading = true;
    startupFailed = false;
    notifyListeners();
    try {
      languageMode = await languageStore.read();
      accentColor = await accentStore.read();
      await records.initialize();
      latest = await records.latestWeight();
      _plans = await records.plans();
      _weekly.clear();
      for (final plan in _plans) {
        _weekly[plan.id] = await records.planDays(plan.id);
      }
      _overrides.clear();
      for (final day in await records.dayOverrides()) {
        _overrides[day.date] = day.schedule;
      }
      _checkIns.clear();
      for (final entry in await records.checkIns()) {
        _checkIns[entry.date] = entry;
      }
      ready = true;
    } catch (_) {
      startupFailed = true;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> setLanguage(LanguageMode mode) async {
    if (savingLanguage || mode == languageMode) return;
    savingLanguage = true;
    notifyListeners();
    try {
      // Commit the preference before presenting a successful language change.
      await languageStore.write(mode);
      languageMode = mode;
    } finally {
      savingLanguage = false;
      notifyListeners();
    }
  }

  Future<void> saveWeight(WeightEntry entry) async {
    await records.saveWeight(entry);
    if (latest == null || entry.date.compareTo(latest!.date) >= 0) {
      latest = entry;
    }
    notifyListeners();
  }

  Future<void> setAccent(AccentColor color) async {
    if (savingAccent || color == accentColor) return;
    savingAccent = true;
    notifyListeners();
    try {
      await accentStore.write(color);
      accentColor = color;
    } finally {
      savingAccent = false;
      notifyListeners();
    }
  }

  Future<void> _changePlans(
    Future<List<TrainingPlan>> Function() operation,
  ) async {
    if (savingPlan || savingSchedule) {
      throw StateError('Plan operation already in progress');
    }
    savingPlan = true;
    notifyListeners();
    try {
      _plans = await operation();
    } finally {
      savingPlan = false;
      notifyListeners();
    }
  }

  Future<void> createPlan(String name) =>
      _changePlans(() => records.createPlan(name));
  Future<void> renamePlan(String id, String name) =>
      _changePlans(() => records.renamePlan(id, name));
  Future<void> activatePlan(String id) =>
      _changePlans(() => records.activatePlan(id));
  Future<void> deletePlan(String id) =>
      _changePlans(() => records.deletePlan(id));

  Future<void> _changeSchedule(Future<void> Function() operation) async {
    if (savingSchedule || savingPlan) {
      throw StateError('Schedule operation already in progress');
    }
    savingSchedule = true;
    notifyListeners();
    try {
      await operation();
    } finally {
      savingSchedule = false;
      notifyListeners();
    }
  }

  Future<void> saveWeeklySchedule(int weekday, DaySchedule schedule) =>
      _changeSchedule(() async {
        final plan = activePlan;
        if (plan == null) throw StateError('No active plan');
        final day = PlanDay(
          planId: plan.id,
          weekday: weekday,
          schedule: schedule,
        );
        await records.savePlanDay(day);
        _weekly[plan.id] = [
          ...?_weekly[plan.id]?.where((item) => item.weekday != weekday),
          day,
        ];
      });

  Future<void> saveDateSchedule(String date, DaySchedule schedule) =>
      _changeSchedule(() async {
        await records.saveDayOverride(
          DayOverride(date: date, schedule: schedule),
        );
        _overrides[date] = schedule;
      });

  Future<void> restoreDateSchedule(String date) => _changeSchedule(() async {
    await records.clearDayOverride(date);
    _overrides.remove(date);
  });

  Future<void> completeDate(String date) async {
    validatedLocalDate(date);
    if (savingCheckIn || savingSchedule || savingPlan) {
      throw StateError('Record operation in progress');
    }
    final timestamp = now().toLocal();
    if (date.compareTo(localDateKey(timestamp)) > 0) {
      throw ArgumentError('Cannot check in a future date');
    }
    if (_checkIns.containsKey(date)) return;
    final schedule = scheduleForDate(date);
    if (schedule == null) throw StateError('No schedule for date');
    validateSchedule(schedule);
    final entry = CheckIn(
      date: date,
      kind: schedule.kind,
      bodyParts: List.unmodifiable(schedule.bodyParts),
      completedAt: timestamp,
    );
    savingCheckIn = true;
    notifyListeners();
    try {
      await records.saveCheckIn(entry);
      _checkIns[date] = entry;
    } finally {
      savingCheckIn = false;
      notifyListeners();
    }
  }

  Future<void> removeCheckIn(String date) async {
    validatedLocalDate(date);
    if (savingCheckIn) throw StateError('Check-in operation in progress');
    savingCheckIn = true;
    notifyListeners();
    try {
      await records.deleteCheckIn(date);
      _checkIns.remove(date);
    } finally {
      savingCheckIn = false;
      notifyListeners();
    }
  }
}
