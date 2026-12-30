import 'package:flutter/material.dart';

import '../data/accent_store.dart';
import '../data/language_store.dart';
import '../data/local_record_store.dart';
import '../data/nutrition_config_store.dart';
import '../data/theme_store.dart';
import '../domain/accent_color.dart';
import '../domain/models.dart';
import '../domain/nutrition_config.dart';
import '../services/backup_service.dart';
import '../services/calculation_service.dart';

export '../services/backup_service.dart' show BackupPayload;

class DailyNutritionPoint {
  const DailyNutritionPoint({
    required this.date,
    required this.logged,
    this.target,
    this.schedule,
    this.checkIn,
  });

  final String date;
  final MacroTargets logged;
  final MacroTargets? target;
  final DaySchedule? schedule;
  final CheckIn? checkIn;
}

class _FallbackNutritionConfigStore implements NutritionConfigStore {
  NutritionConfig _config = NutritionConfig.defaults;
  @override
  Future<NutritionConfig> read() async => _config;
  @override
  Future<void> write(NutritionConfig config) async {
    config.validate();
    _config = config;
  }
}

class _FallbackThemeModeStore implements ThemeModeStore {
  ThemeMode _mode = ThemeMode.system;
  @override
  Future<ThemeMode> read() async => _mode;
  @override
  Future<void> write(ThemeMode mode) async {
    _mode = mode;
  }
}

class AppController extends ChangeNotifier {
  AppController({
    required this.languageStore,
    required this.records,
    required this.accentStore,
    NutritionConfigStore? nutritionConfigStore,
    ThemeModeStore? themeModeStore,
    this.calculation = const ConfigurableCalculationService(),
    DateTime Function()? now,
  }) : nutritionConfigStore =
           nutritionConfigStore ?? _FallbackNutritionConfigStore(),
       themeModeStore = themeModeStore ?? _FallbackThemeModeStore(),
       now = now ?? DateTime.now;
  final DateTime Function() now;
  final LanguageStore languageStore;
  final RecordStore records;
  final AccentStore accentStore;
  final NutritionConfigStore nutritionConfigStore;
  final ThemeModeStore themeModeStore;
  AccentColor accentColor = AccentColor.defaultColor;
  bool savingAccent = false;
  ThemeMode themeMode = ThemeMode.system;
  bool savingThemeMode = false;
  NutritionConfig nutritionConfig = NutritionConfig.defaults;
  bool savingNutritionConfig = false;
  final CalculationService calculation;
  LanguageMode languageMode = LanguageMode.system;
  WeightEntry? latest;
  bool savingWeight = false;
  List<WeightEntry> _weightHistory = const [];
  List<WeightEntry> get weightHistory => List.unmodifiable(_weightHistory);
  double? get latestWeightDelta {
    if (_weightHistory.length < 2) return null;
    final diff =
        _weightHistory.last.kilograms -
        _weightHistory[_weightHistory.length - 2].kilograms;
    final rounded = (diff * 10).round() / 10;
    return rounded == 0 ? 0.0 : rounded;
  }

  double? get averageRecentWeight {
    if (_weightHistory.isEmpty) return null;
    final sum = _weightHistory.fold<double>(
      0,
      (total, entry) => total + entry.kilograms,
    );
    return MacroTargets.round1(sum / _weightHistory.length);
  }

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
  final Map<String, List<MealEntry>> _mealsByDate = {};
  bool savingMeal = false;
  bool restoringBackup = false;
  CheckIn? checkInFor(String date) => _checkIns[date];
  List<CheckIn> get checkIns => List.unmodifiable(_checkIns.values);

  /// Consecutive days checked in up to today (or yesterday if today not yet done).
  int get currentStreak {
    if (_checkIns.isEmpty) return 0;
    final current = now();
    final today = DateTime(current.year, current.month, current.day);
    var cursor = _checkIns.containsKey(localDateKey(today))
        ? today
        : DateTime(today.year, today.month, today.day - 1);
    var streak = 0;
    while (_checkIns.containsKey(localDateKey(cursor))) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }

  ({int training, int rest}) monthCheckInCounts(int year, int month) {
    var training = 0;
    var rest = 0;
    for (final entry in _checkIns.values) {
      final d = DateTime.parse(entry.date);
      if (d.year == year && d.month == month) {
        if (entry.kind == DayKind.training) {
          training++;
        } else {
          rest++;
        }
      }
    }
    return (training: training, rest: rest);
  }

  DaySchedule? weeklySchedule(int weekday) => _weekly[activePlan?.id]
      ?.where((day) => day.weekday == weekday)
      .firstOrNull
      ?.schedule;
  bool hasOverride(String date) => _overrides.containsKey(date);
  DaySchedule? scheduleForDate(String date) =>
      _overrides[date] ?? weeklySchedule(validatedLocalDate(date).weekday);

  bool hasMealsLoaded(String date) => _mealsByDate.containsKey(date);

  List<MealEntry> mealsForDate(String date) =>
      List.unmodifiable(_mealsByDate[date] ?? const []);

  List<MealEntry> mealsForDateAndType(String date, MealType type) =>
      List.unmodifiable(
        (_mealsByDate[date] ?? const []).where((entry) => entry.type == type),
      );

  MacroTargets mealTotalsForDate(String date) =>
      (_mealsByDate[date] ?? const []).fold(
        MacroTargets.zero,
        (total, item) =>
            total +
            MacroTargets(
              carbsG: item.carbsG,
              proteinG: item.proteinG,
              fatG: item.fatG,
            ),
      );

  MacroTargets mealTotalsForType(String date, MealType type) =>
      mealsForDateAndType(date, type).fold(
        MacroTargets.zero,
        (total, item) =>
            total +
            MacroTargets(
              carbsG: item.carbsG,
              proteinG: item.proteinG,
              fatG: item.fatG,
            ),
      );

  CalculationResult? nutritionTargetsForDate(String date) {
    final weight = latest;
    final schedule = scheduleForDate(date);
    if (weight == null || schedule == null) return null;
    final service = calculation;
    if (service is ConfigurableCalculationService) {
      return service.calculateForSchedule(
        weightKg: weight.kilograms,
        schedule: schedule,
        config: nutritionConfig,
      );
    }
    return null;
  }

  List<DailyNutritionPoint> weeklyNutritionPoints(
    DateTime endDate, {
    int days = 7,
  }) {
    if (days <= 0) return const [];
    final start = DateTime(
      endDate.year,
      endDate.month,
      endDate.day - (days - 1),
    );
    final points = <DailyNutritionPoint>[];
    for (var i = 0; i < days; i++) {
      final date = localDateKey(
        DateTime(start.year, start.month, start.day + i),
      );
      points.add(
        DailyNutritionPoint(
          date: date,
          logged: mealTotalsForDate(date),
          target: nutritionTargetsForDate(date)?.daily,
          schedule: scheduleForDate(date),
          checkIn: checkInFor(date),
        ),
      );
    }
    return points;
  }

  Locale? get locale => switch (languageMode) {
    LanguageMode.system => null,
    LanguageMode.zh => const Locale('zh'),
    LanguageMode.en => const Locale('en'),
  };

  Future<void> _preloadRecentMeals() async {
    _mealsByDate.clear();
    final current = now();
    final start = DateTime(current.year, current.month, current.day - 6);
    final startDate = localDateKey(start);
    final endDate = localDateKey(current);
    final entries = await records.mealsInRange(startDate, endDate);
    for (var i = 0; i < 7; i++) {
      final key = localDateKey(
        DateTime(start.year, start.month, start.day + i),
      );
      _mealsByDate[key] = <MealEntry>[];
    }
    for (final entry in entries) {
      _mealsByDate.putIfAbsent(entry.date, () => <MealEntry>[]).add(entry);
    }
  }

  Future<void> _reloadRecordsFromStore() async {
    latest = await records.latestWeight();
    _weightHistory = await records.recentWeights();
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
    await _preloadRecentMeals();
  }

  Future<void> initialize() async {
    if (loading) return;
    loading = true;
    startupFailed = false;
    notifyListeners();
    try {
      languageMode = await languageStore.read();
      accentColor = await accentStore.read();
      themeMode = await themeModeStore.read();
      nutritionConfig = await nutritionConfigStore.read();
      await records.initialize();
      await _reloadRecordsFromStore();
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
    validatedLocalDate(entry.date);
    validatedWeightKg(entry.kilograms);
    if (savingWeight) throw StateError('Weight operation already in progress');
    savingWeight = true;
    notifyListeners();
    try {
      await records.saveWeight(entry);
      final history = await records.recentWeights();
      _weightHistory = history;
      if (latest == null || entry.date.compareTo(latest!.date) >= 0) {
        latest = entry;
      }
    } finally {
      savingWeight = false;
      notifyListeners();
    }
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

  Future<void> setThemeMode(ThemeMode mode) async {
    if (savingThemeMode || mode == themeMode) return;
    savingThemeMode = true;
    notifyListeners();
    try {
      await themeModeStore.write(mode);
      themeMode = mode;
    } finally {
      savingThemeMode = false;
      notifyListeners();
    }
  }

  Future<void> setNutritionConfig(NutritionConfig config) async {
    config.validate();
    if (savingNutritionConfig) {
      throw StateError('Nutrition config operation already in progress');
    }
    savingNutritionConfig = true;
    notifyListeners();
    try {
      await nutritionConfigStore.write(config);
      nutritionConfig = config;
    } finally {
      savingNutritionConfig = false;
      notifyListeners();
    }
  }

  Future<void> loadMealsForDate(String date) async {
    validatedLocalDate(date);
    final entries = await records.mealsForDate(date);
    _mealsByDate[date] = entries;
    notifyListeners();
  }

  Future<void> loadMealsInRange(String startDate, String endDate) async {
    final start = validatedLocalDate(startDate);
    final end = validatedLocalDate(endDate);
    final entries = await records.mealsInRange(startDate, endDate);
    final grouped = <String, List<MealEntry>>{};
    if (startDate.compareTo(endDate) <= 0) {
      var dayOffset = 0;
      while (true) {
        final current = DateTime(
          start.year,
          start.month,
          start.day + dayOffset,
        );
        final key = localDateKey(current);
        grouped[key] = <MealEntry>[];
        if (key == endDate || current.isAfter(end)) break;
        dayOffset++;
      }
    }
    for (final entry in entries) {
      grouped.putIfAbsent(entry.date, () => <MealEntry>[]).add(entry);
    }
    for (final MapEntry(:key, :value) in grouped.entries) {
      _mealsByDate[key] = value;
    }
    notifyListeners();
  }

  Future<void> ensureMealsLoaded(String date) async {
    validatedLocalDate(date);
    if (_mealsByDate.containsKey(date)) return;
    await loadMealsForDate(date);
  }

  Future<MealEntry> saveMeal(MealEntry entry) async {
    validatedMealEntry(entry);
    if (savingMeal) throw StateError('Meal operation already in progress');
    savingMeal = true;
    notifyListeners();
    try {
      final saved = await records.saveMeal(entry);
      if (!_mealsByDate.containsKey(saved.date)) {
        _mealsByDate[saved.date] = await records.mealsForDate(saved.date);
      } else {
        final list = [...?_mealsByDate[saved.date]];
        final index = list.indexWhere((item) => item.id == saved.id);
        if (index >= 0) {
          list[index] = saved;
        } else {
          list.add(saved);
        }
        _mealsByDate[saved.date] = list;
      }
      return saved;
    } finally {
      savingMeal = false;
      notifyListeners();
    }
  }

  Future<void> deleteMeal(String date, String id) async {
    validatedLocalDate(date);
    if (savingMeal) throw StateError('Meal operation already in progress');
    savingMeal = true;
    notifyListeners();
    try {
      await records.deleteMeal(id);
      if (!_mealsByDate.containsKey(date)) {
        _mealsByDate[date] = await records.mealsForDate(date);
      } else {
        _mealsByDate[date] = [
          ...?_mealsByDate[date]?.where((item) => item.id != id),
        ];
      }
    } finally {
      savingMeal = false;
      notifyListeners();
    }
  }

  Future<List<MealEntry>> copyMealsFromDate(
    String fromDate,
    String toDate,
  ) async {
    validatedLocalDate(fromDate);
    validatedLocalDate(toDate);
    if (savingMeal) throw StateError('Meal operation already in progress');
    savingMeal = true;
    notifyListeners();
    try {
      final source = await records.mealsForDate(fromDate);
      _mealsByDate[fromDate] = source;
      if (source.isEmpty) return const [];
      final clones = [
        for (final item in source)
          MealEntry(
            id: '',
            date: toDate,
            type: item.type,
            foodName: item.foodName,
            carbsG: item.carbsG,
            proteinG: item.proteinG,
            fatG: item.fatG,
            note: item.note,
          ),
      ];
      final saved = await records.saveMealsBatch(clones);
      if (!_mealsByDate.containsKey(toDate)) {
        _mealsByDate[toDate] = await records.mealsForDate(toDate);
      } else {
        _mealsByDate[toDate] = [..._mealsByDate[toDate]!, ...saved];
      }
      return saved;
    } finally {
      savingMeal = false;
      notifyListeners();
    }
  }

  Future<void> deleteMealsBatch(String date, List<String> ids) async {
    validatedLocalDate(date);
    if (ids.isEmpty) return;
    if (savingMeal) throw StateError('Meal operation already in progress');
    savingMeal = true;
    notifyListeners();
    try {
      await records.deleteMealsBatch(ids);
      if (!_mealsByDate.containsKey(date)) {
        _mealsByDate[date] = await records.mealsForDate(date);
      } else {
        final idSet = ids.toSet();
        _mealsByDate[date] = [
          ...?_mealsByDate[date]?.where((item) => !idSet.contains(item.id)),
        ];
      }
    } finally {
      savingMeal = false;
      notifyListeners();
    }
  }

  Future<List<MealEntry>> frequentFoods({MealType? type, int limit = 6}) =>
      records.frequentFoods(type: type, limit: limit);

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
  Future<void> deletePlan(String id) => _changePlans(() async {
    final remaining = await records.deletePlan(id);
    _weekly.remove(id);
    return remaining;
  });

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

  Future<void> applyWeeklyTemplate(Map<int, DaySchedule> template) async {
    for (final weekday in template.keys) {
      if (weekday < 1 || weekday > 7) {
        throw ArgumentError('Invalid weekday: $weekday');
      }
    }
    for (var weekday = 1; weekday <= 7; weekday++) {
      final schedule = template[weekday];
      if (schedule == null) {
        throw ArgumentError('Weekly template must specify all 7 weekdays');
      }
      validateSchedule(schedule);
    }
    await _changeSchedule(() async {
      final plan = activePlan;
      if (plan == null) throw StateError('No active plan');
      final days = [
        for (var weekday = 1; weekday <= 7; weekday++)
          PlanDay(
            planId: plan.id,
            weekday: weekday,
            schedule: template[weekday]!,
          ),
      ];
      await records.savePlanDaysBatch(plan.id, days);
      _weekly[plan.id] = days;
    });
  }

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

  Future<BackupPayload> buildBackupSnapshot() async {
    final allPlans = await records.plans();
    final allPlanDays = <PlanDay>[];
    for (final plan in allPlans) {
      allPlanDays.addAll(await records.planDays(plan.id));
    }
    final allOverrides = await records.dayOverrides();
    final allWeights = await records.allWeights();
    final allCheckIns = await records.checkIns();
    final allMeals = await records.allMeals();
    return BackupPayload(
      exportedAt: now().toUtc(),
      languageMode: languageMode,
      themeMode: themeMode,
      accentColor: accentColor,
      nutritionConfig: nutritionConfig,
      plans: allPlans,
      planDays: allPlanDays,
      dayOverrides: allOverrides,
      weights: allWeights,
      checkIns: allCheckIns,
      meals: allMeals,
    );
  }

  Future<String> exportBackupJson() async {
    final snapshot = await buildBackupSnapshot();
    return encodeBackup(snapshot);
  }

  Future<BackupPayload> importBackupJson(String raw) async {
    final payload = parseBackup(raw);
    if (restoringBackup ||
        savingPlan ||
        savingSchedule ||
        savingCheckIn ||
        savingMeal ||
        savingWeight ||
        savingLanguage ||
        savingAccent ||
        savingThemeMode ||
        savingNutritionConfig) {
      throw StateError('Another operation is already in progress');
    }
    restoringBackup = true;
    notifyListeners();
    try {
      await records.replaceAllData(
        plans: payload.plans,
        planDays: payload.planDays,
        dayOverrides: payload.dayOverrides,
        weights: payload.weights,
        checkIns: payload.checkIns,
        meals: payload.meals,
      );
      await languageStore.write(payload.languageMode);
      await themeModeStore.write(payload.themeMode);
      await accentStore.write(payload.accentColor);
      await nutritionConfigStore.write(payload.nutritionConfig);
      languageMode = await languageStore.read();
      themeMode = await themeModeStore.read();
      accentColor = await accentStore.read();
      nutritionConfig = await nutritionConfigStore.read();
      await _reloadRecordsFromStore();
      return payload;
    } finally {
      restoringBackup = false;
      notifyListeners();
    }
  }
}
