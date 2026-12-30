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
  Future<void> close() async {}
}
