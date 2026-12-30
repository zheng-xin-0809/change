import 'package:flutter/material.dart';
import 'package:fit_notes/data/accent_store.dart';
import 'package:fit_notes/data/language_store.dart';
import 'package:fit_notes/data/local_record_store.dart';
import 'package:fit_notes/data/nutrition_config_store.dart';
import 'package:fit_notes/data/theme_store.dart';
import 'package:fit_notes/domain/accent_color.dart';
import 'package:fit_notes/domain/models.dart';
import 'package:fit_notes/domain/nutrition_config.dart';

class MemoryThemeModeStore implements ThemeModeStore {
  ThemeMode mode = ThemeMode.system;
  bool failWrite = false;

  @override
  Future<ThemeMode> read() async => mode;

  @override
  Future<void> write(ThemeMode value) async {
    if (failWrite) throw StateError('Simulated unavailable storage');
    mode = value;
  }
}

class MemoryLanguageStore implements LanguageStore {
  LanguageMode mode = LanguageMode.system;
  bool failWrite = false;
  @override
  Future<LanguageMode> read() async => mode;
  @override
  Future<void> write(LanguageMode value) async {
    if (failWrite) throw StateError('Simulated unavailable storage');
    mode = value;
  }
}

class MemoryAccentStore implements AccentStore {
  AccentColor color = AccentColor.defaultColor;
  bool failWrite = false;

  @override
  Future<AccentColor> read() async => color;

  @override
  Future<void> write(AccentColor value) async {
    if (failWrite) throw StateError('Simulated unavailable storage');
    color = value;
  }
}

class MemoryNutritionConfigStore implements NutritionConfigStore {
  NutritionConfig config = NutritionConfig.defaults;
  bool failWrite = false;

  @override
  Future<NutritionConfig> read() async => config;

  @override
  Future<void> write(NutritionConfig value) async {
    value.validate();
    if (failWrite) throw StateError('Simulated unavailable storage');
    config = value;
  }
}

class MemoryRecordStore implements RecordStore {
  final Map<String, WeightEntry> weights = {};
  List<TrainingPlan> savedPlans = [];
  int _nextPlanId = 0;
  int _nextMealId = 0;
  bool failPlans = false;
  bool failSave = false;
  bool failInitialize = false;
  final Map<String, PlanDay> days = {};
  final Map<String, DayOverride> overrides = {};
  final Map<String, CheckIn> savedCheckIns = {};
  final Map<String, MealEntry> savedMeals = {};

  @override
  Future<List<MealEntry>> mealsForDate(String date) async {
    validatedLocalDate(date);
    return savedMeals.values.where((meal) => meal.date == date).toList();
  }

  @override
  Future<List<MealEntry>> allMeals() async {
    final entries = savedMeals.values.toList();
    final indexed = [for (var i = 0; i < entries.length; i++) (i, entries[i])]
      ..sort((a, b) {
        final byDate = a.$2.date.compareTo(b.$2.date);
        return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
      });
    return [for (final (_, meal) in indexed) meal];
  }

  @override
  Future<List<MealEntry>> mealsInRange(String startDate, String endDate) async {
    validatedLocalDate(startDate);
    validatedLocalDate(endDate);
    final entries = savedMeals.values.toList();
    final indexed =
        [
          for (var i = 0; i < entries.length; i++)
            if (entries[i].date.compareTo(startDate) >= 0 &&
                entries[i].date.compareTo(endDate) <= 0)
              (i, entries[i]),
        ]..sort((a, b) {
          final byDate = a.$2.date.compareTo(b.$2.date);
          return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
        });
    return [for (final (_, meal) in indexed) meal];
  }

  @override
  Future<MealEntry> saveMeal(MealEntry entry) async {
    if (failSave) throw StateError('Storage write failed');
    final normalized = validatedMealEntry(entry);
    final id = normalized.id.isEmpty ? 'meal_${_nextMealId++}' : normalized.id;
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
    savedMeals.remove(id);
    savedMeals[id] = saved;
    return saved;
  }

  @override
  Future<List<MealEntry>> saveMealsBatch(List<MealEntry> entries) async {
    if (failSave) throw StateError('Storage write failed');
    if (entries.isEmpty) return const [];
    final prepared = <MealEntry>[];
    for (final entry in entries) {
      final normalized = validatedMealEntry(entry);
      final id = normalized.id.isEmpty
          ? 'meal_${_nextMealId++}'
          : normalized.id;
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
    for (final saved in prepared) {
      savedMeals.remove(saved.id);
      savedMeals[saved.id] = saved;
    }
    return prepared;
  }

  @override
  Future<void> deleteMeal(String id) async {
    if (failSave) throw StateError('Storage write failed');
    savedMeals.remove(id);
  }

  @override
  Future<void> deleteMealsBatch(List<String> ids) async {
    if (ids.isEmpty) return;
    for (final id in ids) {
      if (id.trim().isEmpty) {
        throw ArgumentError('Meal ID cannot be empty');
      }
    }
    if (failSave) throw StateError('Storage write failed');
    for (final id in ids) {
      savedMeals.remove(id);
    }
  }

  @override
  Future<List<MealEntry>> frequentFoods({MealType? type, int limit = 6}) async {
    if (limit <= 0) return const [];
    final allEntries = savedMeals.values.toList();

    List<MealEntry> rank(Iterable<(int, MealEntry)> indexed) {
      final groups =
          <
            (String, double, double, double),
            ({int count, int lastIndex, MealEntry entry})
          >{};
      for (final (index, entry) in indexed) {
        final key = (entry.foodName, entry.carbsG, entry.proteinG, entry.fatG);
        final prev = groups[key];
        groups[key] = (
          count: (prev?.count ?? 0) + 1,
          lastIndex: index,
          entry: entry,
        );
      }
      final sorted = groups.values.toList()
        ..sort((a, b) {
          final byCount = b.count.compareTo(a.count);
          return byCount != 0 ? byCount : b.lastIndex.compareTo(a.lastIndex);
        });
      return [for (final item in sorted) item.entry];
    }

    final results = <MealEntry>[];
    final seen = <(String, double, double, double)>{};

    void append(Iterable<MealEntry> items) {
      for (final entry in items) {
        if (results.length >= limit) break;
        final key = (entry.foodName, entry.carbsG, entry.proteinG, entry.fatG);
        if (seen.add(key)) {
          results.add(entry);
        }
      }
    }

    if (type != null) {
      append(
        rank([
          for (var i = 0; i < allEntries.length; i++)
            if (allEntries[i].type == type) (i, allEntries[i]),
        ]),
      );
    }

    if (results.length < limit) {
      append(
        rank([for (var i = 0; i < allEntries.length; i++) (i, allEntries[i])]),
      );
    }

    return results;
  }

  @override
  Future<List<CheckIn>> checkIns() async => savedCheckIns.values.toList();
  @override
  Future<void> saveCheckIn(CheckIn entry) async {
    if (failSave) throw StateError('Storage write failed');
    validateCheckIn(entry);
    if (savedCheckIns.containsKey(entry.date)) {
      throw StateError('Already checked in');
    }
    savedCheckIns[entry.date] = entry;
  }

  @override
  Future<void> deleteCheckIn(String date) async {
    if (failSave) throw StateError('Storage write failed');
    savedCheckIns.remove(date);
  }

  @override
  Future<List<PlanDay>> planDays(String planId) async =>
      days.values.where((day) => day.planId == planId).toList();
  @override
  Future<List<DayOverride>> dayOverrides() async => overrides.values.toList();
  @override
  Future<void> savePlanDay(PlanDay day) async {
    if (failSave) throw StateError('Storage write failed');
    validateSchedule(day.schedule);
    days['${day.planId}_${day.weekday}'] = day;
  }

  @override
  Future<void> savePlanDaysBatch(String planId, List<PlanDay> batchDays) async {
    final seenWeekdays = <int>{};
    for (final day in batchDays) {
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
    if (failSave) throw StateError('Storage write failed');
    if (!savedPlans.any((plan) => plan.id == planId)) {
      throw StateError('Plan no longer exists');
    }
    for (final day in batchDays) {
      days['${day.planId}_${day.weekday}'] = day;
    }
  }

  @override
  Future<void> saveDayOverride(DayOverride day) async {
    if (failSave) throw StateError('Storage write failed');
    validatedLocalDate(day.date);
    validateSchedule(day.schedule);
    overrides[day.date] = day;
  }

  @override
  Future<void> clearDayOverride(String date) async {
    if (failSave) throw StateError('Storage write failed');
    overrides.remove(date);
  }

  @override
  Future<DaySchedule?> scheduleForDate(String planId, String date) async =>
      overrides[date]?.schedule ??
      days['${planId}_${validatedLocalDate(date).weekday}']?.schedule;
  @override
  Future<void> initialize() async {
    if (failInitialize) throw StateError('Unavailable storage');
  }

  @override
  Future<WeightEntry?> latestWeight() async {
    if (weights.isEmpty) return null;
    return weights[(weights.keys.toList()..sort()).last];
  }

  @override
  Future<List<WeightEntry>> recentWeights({int limit = 14}) async {
    final sorted = weights.keys.toList()..sort();
    final slice = sorted.length > limit
        ? sorted.sublist(sorted.length - limit)
        : sorted;
    return slice.map((key) => weights[key]!).toList();
  }

  @override
  Future<List<WeightEntry>> allWeights() async {
    final sorted = weights.keys.toList()..sort();
    return sorted.map((key) => weights[key]!).toList();
  }

  @override
  Future<WeightEntry?> weightFor(String date) async => weights[date];
  @override
  Future<void> saveWeight(WeightEntry entry) async {
    validatedLocalDate(entry.date);
    validatedWeightKg(entry.kilograms);
    if (failSave) throw StateError('Storage write failed');
    weights[entry.date] = entry;
  }

  @override
  Future<List<TrainingPlan>> plans() async => List.of(savedPlans);

  void _checkPlanWrite() {
    if (failPlans) throw StateError('Plan storage unavailable');
  }

  @override
  Future<List<TrainingPlan>> createPlan(String name) async {
    _checkPlanWrite();
    savedPlans.add(
      TrainingPlan(
        id: 'plan_${_nextPlanId++}',
        name: validatedPlanName(name),
        active: !savedPlans.any((plan) => plan.active),
      ),
    );
    return plans();
  }

  @override
  Future<List<TrainingPlan>> renamePlan(String id, String name) async {
    _checkPlanWrite();
    final normalized = validatedPlanName(name);
    savedPlans = savedPlans
        .map(
          (plan) => plan.id == id
              ? TrainingPlan(id: id, name: normalized, active: plan.active)
              : plan,
        )
        .toList();
    return plans();
  }

  @override
  Future<List<TrainingPlan>> activatePlan(String id) async {
    _checkPlanWrite();
    savedPlans = savedPlans
        .map(
          (plan) =>
              TrainingPlan(id: plan.id, name: plan.name, active: plan.id == id),
        )
        .toList();
    return plans();
  }

  @override
  Future<List<TrainingPlan>> deletePlan(String id) async {
    _checkPlanWrite();
    savedPlans.removeWhere((plan) => plan.id == id);
    days.removeWhere((key, day) => day.planId == id);
    if (savedPlans.isNotEmpty && !savedPlans.any((plan) => plan.active)) {
      final first = savedPlans.first;
      savedPlans[0] = TrainingPlan(
        id: first.id,
        name: first.name,
        active: true,
      );
    }
    return plans();
  }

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

    if (failSave || failPlans) throw StateError('Storage write failed');

    savedPlans = normalizedPlans;
    days
      ..clear()
      ..addEntries(
        normalizedPlanDays.map(
          (day) => MapEntry('${day.planId}_${day.weekday}', day),
        ),
      );
    overrides
      ..clear()
      ..addEntries(
        dayOverrides.map((override) => MapEntry(override.date, override)),
      );
    this.weights
      ..clear()
      ..addEntries(weights.map((weight) => MapEntry(weight.date, weight)));
    savedCheckIns
      ..clear()
      ..addEntries(checkIns.map((checkIn) => MapEntry(checkIn.date, checkIn)));
    savedMeals
      ..clear()
      ..addEntries(normalizedMeals.map((meal) => MapEntry(meal.id, meal)));
  }

  @override
  Future<void> close() async {}
}
