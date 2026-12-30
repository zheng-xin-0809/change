import 'dart:convert';

import 'package:flutter/material.dart' show ThemeMode;

import '../domain/accent_color.dart';
import '../domain/models.dart';
import '../domain/nutrition_config.dart';

class BackupPayload {
  BackupPayload({
    this.formatVersion = currentFormatVersion,
    required this.exportedAt,
    required this.languageMode,
    required this.themeMode,
    required this.accentColor,
    required this.nutritionConfig,
    required List<TrainingPlan> plans,
    required List<PlanDay> planDays,
    required List<DayOverride> dayOverrides,
    required List<WeightEntry> weights,
    required List<CheckIn> checkIns,
    required List<MealEntry> meals,
  }) : plans = List.unmodifiable(plans),
       planDays = List.unmodifiable(planDays),
       dayOverrides = List.unmodifiable(dayOverrides),
       weights = List.unmodifiable(weights),
       checkIns = List.unmodifiable(checkIns),
       meals = List.unmodifiable(meals);

  static const int currentFormatVersion = 1;

  final int formatVersion;
  final DateTime exportedAt;
  final LanguageMode languageMode;
  final ThemeMode themeMode;
  final AccentColor accentColor;
  final NutritionConfig nutritionConfig;
  final List<TrainingPlan> plans;
  final List<PlanDay> planDays;
  final List<DayOverride> dayOverrides;
  final List<WeightEntry> weights;
  final List<CheckIn> checkIns;
  final List<MealEntry> meals;
}

String encodeBackup(BackupPayload payload) {
  if (payload.formatVersion != BackupPayload.currentFormatVersion) {
    throw ArgumentError(
      'Unsupported backup format version: ${payload.formatVersion}',
    );
  }
  payload.nutritionConfig.validate();

  final data = <String, Object?>{
    'formatVersion': payload.formatVersion,
    'exportedAt': payload.exportedAt.toUtc().toIso8601String(),
    'preferences': {
      'languageMode': payload.languageMode.name,
      'themeMode': payload.themeMode.name,
      'accentColor': payload.accentColor.hex,
      'nutritionConfig': {
        'training': payload.nutritionConfig.trainingRates.toJson(),
        'rest': payload.nutritionConfig.restRates.toJson(),
        'splits': {
          for (final scenario in AllocationScenario.values)
            scenario.id: payload.nutritionConfig.splitFor(scenario).toJson(),
        },
      },
    },
    'plans': [
      for (final plan in payload.plans)
        {'id': plan.id, 'name': plan.name, 'active': plan.active},
    ],
    'planDays': [
      for (final day in payload.planDays)
        {
          'planId': day.planId,
          'weekday': day.weekday,
          ..._encodeSchedule(day.schedule),
        },
    ],
    'dayOverrides': [
      for (final override in payload.dayOverrides)
        {'date': override.date, ..._encodeSchedule(override.schedule)},
    ],
    'weights': [
      for (final weight in payload.weights)
        {'date': weight.date, 'kilograms': weight.kilograms},
    ],
    'checkIns': [
      for (final checkIn in payload.checkIns)
        {
          'date': checkIn.date,
          'kind': checkIn.kind.name,
          'bodyParts': [for (final part in checkIn.bodyParts) part.id],
          'completedAt': checkIn.completedAt.toUtc().toIso8601String(),
        },
    ],
    'meals': [
      for (final meal in payload.meals)
        {
          'id': meal.id,
          'date': meal.date,
          'type': meal.type.id,
          'foodName': meal.foodName,
          'carbsG': meal.carbsG,
          'proteinG': meal.proteinG,
          'fatG': meal.fatG,
          'note': meal.note,
        },
    ],
  };

  return const JsonEncoder.withIndent('  ').convert(data);
}

BackupPayload parseBackup(String raw) {
  final dynamic decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    rethrow;
  } catch (error) {
    throw FormatException('Invalid JSON backup: $error');
  }

  final root = _requireMap(decoded, 'backup root');

  final formatVersion = _requireInt(root['formatVersion'], 'formatVersion');
  if (formatVersion != BackupPayload.currentFormatVersion) {
    throw FormatException('Unsupported backup formatVersion: $formatVersion');
  }

  final exportedAtRaw = _requireString(root['exportedAt'], 'exportedAt');
  final exportedAt = DateTime.tryParse(exportedAtRaw);
  if (exportedAt == null) {
    throw FormatException('Invalid exportedAt timestamp: $exportedAtRaw');
  }

  final prefs = _requireMap(root['preferences'], 'preferences');
  final languageMode = _parseLanguageMode(
    _requireString(prefs['languageMode'], 'preferences.languageMode'),
  );
  final themeMode = _parseThemeMode(
    _requireString(prefs['themeMode'], 'preferences.themeMode'),
  );
  final accentRaw = _requireString(
    prefs['accentColor'],
    'preferences.accentColor',
  );
  final accentColor = AccentColor.parse(accentRaw);
  if (accentColor == null) {
    throw FormatException('Invalid accentColor: $accentRaw');
  }
  final nutritionConfig = _parseNutritionConfig(
    _requireMap(prefs['nutritionConfig'], 'preferences.nutritionConfig'),
  );

  final rawPlans = _requireList(root['plans'], 'plans');
  final plans = <TrainingPlan>[];
  final planIds = <String>{};
  var activePlans = 0;
  for (var i = 0; i < rawPlans.length; i++) {
    final item = _requireMap(rawPlans[i], 'plans[$i]');
    final id = _requireString(item['id'], 'plans[$i].id').trim();
    if (id.isEmpty) {
      throw FormatException('plans[$i].id cannot be empty');
    }
    if (!planIds.add(id)) {
      throw FormatException('Duplicate plan ID: $id');
    }
    final name = validatedPlanName(
      _requireString(item['name'], 'plans[$i].name'),
    );
    final active = _requireBool(item['active'], 'plans[$i].active');
    if (active) activePlans++;
    plans.add(TrainingPlan(id: id, name: name, active: active));
  }
  if (activePlans > 1) {
    throw FormatException('Backup contains more than one active plan');
  }

  final rawPlanDays = _requireList(root['planDays'], 'planDays');
  final planDays = <PlanDay>[];
  final seenPlanDays = <(String, int)>{};
  for (var i = 0; i < rawPlanDays.length; i++) {
    final item = _requireMap(rawPlanDays[i], 'planDays[$i]');
    final planId = _requireString(item['planId'], 'planDays[$i].planId').trim();
    if (!planIds.contains(planId)) {
      throw FormatException(
        'planDays[$i].planId references unknown plan: $planId',
      );
    }
    final weekday = _requireInt(item['weekday'], 'planDays[$i].weekday');
    if (weekday < 1 || weekday > 7) {
      throw ArgumentError('Invalid weekday: $weekday');
    }
    if (!seenPlanDays.add((planId, weekday))) {
      throw FormatException('Duplicate planDay for $planId/$weekday');
    }
    final schedule = _parseSchedule(item, 'planDays[$i]');
    planDays.add(PlanDay(planId: planId, weekday: weekday, schedule: schedule));
  }

  final rawOverrides = _requireList(root['dayOverrides'], 'dayOverrides');
  final dayOverrides = <DayOverride>[];
  final seenOverrideDates = <String>{};
  for (var i = 0; i < rawOverrides.length; i++) {
    final item = _requireMap(rawOverrides[i], 'dayOverrides[$i]');
    final date = _requireString(item['date'], 'dayOverrides[$i].date');
    validatedLocalDate(date);
    if (!seenOverrideDates.add(date)) {
      throw FormatException('Duplicate dayOverride date: $date');
    }
    final schedule = _parseSchedule(item, 'dayOverrides[$i]');
    dayOverrides.add(DayOverride(date: date, schedule: schedule));
  }

  final rawWeights = _requireList(root['weights'], 'weights');
  final weights = <WeightEntry>[];
  final seenWeightDates = <String>{};
  for (var i = 0; i < rawWeights.length; i++) {
    final item = _requireMap(rawWeights[i], 'weights[$i]');
    final date = _requireString(item['date'], 'weights[$i].date');
    validatedLocalDate(date);
    if (!seenWeightDates.add(date)) {
      throw FormatException('Duplicate weight date: $date');
    }
    final kg = validatedWeightKg(
      _requireDouble(item['kilograms'], 'weights[$i].kilograms'),
    );
    weights.add(WeightEntry(date: date, kilograms: kg));
  }

  final rawCheckIns = _requireList(root['checkIns'], 'checkIns');
  final checkIns = <CheckIn>[];
  final seenCheckInDates = <String>{};
  for (var i = 0; i < rawCheckIns.length; i++) {
    final item = _requireMap(rawCheckIns[i], 'checkIns[$i]');
    final date = _requireString(item['date'], 'checkIns[$i].date');
    validatedLocalDate(date);
    if (!seenCheckInDates.add(date)) {
      throw FormatException('Duplicate checkIn date: $date');
    }
    final kind = _parseDayKind(
      _requireString(item['kind'], 'checkIns[$i].kind'),
    );
    final bodyParts = _parseBodyParts(
      _requireList(item['bodyParts'], 'checkIns[$i].bodyParts'),
      'checkIns[$i].bodyParts',
    );
    final completedAtRaw = _requireString(
      item['completedAt'],
      'checkIns[$i].completedAt',
    );
    final completedAt = DateTime.tryParse(completedAtRaw);
    if (completedAt == null) {
      throw FormatException(
        'Invalid checkIns[$i].completedAt timestamp: $completedAtRaw',
      );
    }
    final entry = CheckIn(
      date: date,
      kind: kind,
      bodyParts: List.unmodifiable(bodyParts),
      completedAt: completedAt,
    );
    validateCheckIn(entry);
    checkIns.add(entry);
  }

  final rawMeals = _requireList(root['meals'], 'meals');
  final meals = <MealEntry>[];
  final seenMealIds = <String>{};
  for (var i = 0; i < rawMeals.length; i++) {
    final item = _requireMap(rawMeals[i], 'meals[$i]');
    final id = _requireString(item['id'], 'meals[$i].id').trim();
    if (id.isEmpty) {
      throw FormatException('meals[$i].id cannot be empty');
    }
    if (!seenMealIds.add(id)) {
      throw FormatException('Duplicate meal ID: $id');
    }
    final date = _requireString(item['date'], 'meals[$i].date');
    final type = _parseMealType(_requireString(item['type'], 'meals[$i].type'));
    final foodName = _requireString(item['foodName'], 'meals[$i].foodName');
    final carbsG = _requireDouble(item['carbsG'], 'meals[$i].carbsG');
    final proteinG = _requireDouble(item['proteinG'], 'meals[$i].proteinG');
    final fatG = _requireDouble(item['fatG'], 'meals[$i].fatG');
    final note = _requireString(item['note'], 'meals[$i].note');
    final normalized = validatedMealEntry(
      MealEntry(
        id: id,
        date: date,
        type: type,
        foodName: foodName,
        carbsG: carbsG,
        proteinG: proteinG,
        fatG: fatG,
        note: note,
      ),
    );
    meals.add(normalized);
  }

  return BackupPayload(
    formatVersion: formatVersion,
    exportedAt: exportedAt,
    languageMode: languageMode,
    themeMode: themeMode,
    accentColor: accentColor,
    nutritionConfig: nutritionConfig,
    plans: plans,
    planDays: planDays,
    dayOverrides: dayOverrides,
    weights: weights,
    checkIns: checkIns,
    meals: meals,
  );
}

Map<String, Object?> _encodeSchedule(DaySchedule schedule) => {
  'kind': schedule.kind.name,
  'time': schedule.time?.id,
  'bodyParts': [for (final part in schedule.bodyParts) part.id],
  'exerciseIds': List<String>.of(schedule.exerciseIds),
};

DaySchedule _parseSchedule(Map<String, Object?> map, String path) {
  final kind = _parseDayKind(_requireString(map['kind'], '$path.kind'));
  final rawTime = map['time'];
  TrainingTime? time;
  if (rawTime != null) {
    time = _parseTrainingTime(_requireString(rawTime, '$path.time'));
  }
  final bodyParts = _parseBodyParts(
    _requireList(map['bodyParts'], '$path.bodyParts'),
    '$path.bodyParts',
  );
  final rawExerciseIds = _requireList(map['exerciseIds'], '$path.exerciseIds');
  final exerciseIds = <String>[];
  for (var i = 0; i < rawExerciseIds.length; i++) {
    final id = _requireString(
      rawExerciseIds[i],
      '$path.exerciseIds[$i]',
    ).trim();
    if (id.isEmpty) {
      throw FormatException('$path.exerciseIds[$i] cannot be empty');
    }
    exerciseIds.add(id);
  }
  final schedule = DaySchedule(
    kind: kind,
    time: time,
    bodyParts: List.unmodifiable(bodyParts),
    exerciseIds: List.unmodifiable(exerciseIds),
  );
  validateSchedule(schedule);
  return schedule;
}

NutritionConfig _parseNutritionConfig(Map<String, Object?> map) {
  final trainingMap = _requireMap(
    map['training'],
    'preferences.nutritionConfig.training',
  );
  final restMap = _requireMap(map['rest'], 'preferences.nutritionConfig.rest');
  final splitsMap = _requireMap(
    map['splits'],
    'preferences.nutritionConfig.splits',
  );

  final training = MacroRates(
    carbsPerKg: _requireDouble(
      trainingMap['carbs'],
      'preferences.nutritionConfig.training.carbs',
    ),
    proteinPerKg: _requireDouble(
      trainingMap['protein'],
      'preferences.nutritionConfig.training.protein',
    ),
    fatPerKg: _requireDouble(
      trainingMap['fat'],
      'preferences.nutritionConfig.training.fat',
    ),
  );
  final rest = MacroRates(
    carbsPerKg: _requireDouble(
      restMap['carbs'],
      'preferences.nutritionConfig.rest.carbs',
    ),
    proteinPerKg: _requireDouble(
      restMap['protein'],
      'preferences.nutritionConfig.rest.protein',
    ),
    fatPerKg: _requireDouble(
      restMap['fat'],
      'preferences.nutritionConfig.rest.fat',
    ),
  );

  final splits = <AllocationScenario, MealSplit>{};
  for (final scenario in AllocationScenario.values) {
    final scenarioMap = _requireMap(
      splitsMap[scenario.id],
      'preferences.nutritionConfig.splits.${scenario.id}',
    );
    final shares = <MealType, MealShare>{};
    for (final meal in MealType.values) {
      final mealMap = _requireMap(
        scenarioMap[meal.id],
        'preferences.nutritionConfig.splits.${scenario.id}.${meal.id}',
      );
      shares[meal] = MealShare(
        carbsPercent: _requireInt(
          mealMap['carbs'],
          'preferences.nutritionConfig.splits.${scenario.id}.${meal.id}.carbs',
        ),
        proteinPercent: _requireInt(
          mealMap['protein'],
          'preferences.nutritionConfig.splits.${scenario.id}.${meal.id}.protein',
        ),
        fatPercent: _requireInt(
          mealMap['fat'],
          'preferences.nutritionConfig.splits.${scenario.id}.${meal.id}.fat',
        ),
      );
    }
    splits[scenario] = MealSplit(shares);
  }

  final config = NutritionConfig(
    trainingRates: training,
    restRates: rest,
    splits: splits,
  );
  config.validate();
  return config;
}

Map<String, Object?> _requireMap(Object? value, String field) {
  if (value is! Map) {
    throw FormatException('Expected object for $field');
  }
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    if (entry.key is! String) {
      throw FormatException('Expected string key in $field');
    }
    result[entry.key as String] = entry.value;
  }
  return result;
}

List<Object?> _requireList(Object? value, String field) {
  if (value is! List) {
    throw FormatException('Expected list for $field');
  }
  return value.cast<Object?>();
}

String _requireString(Object? value, String field) {
  if (value is! String) {
    throw FormatException('Expected string for $field');
  }
  return value;
}

bool _requireBool(Object? value, String field) {
  if (value is! bool) {
    throw FormatException('Expected boolean for $field');
  }
  return value;
}

int _requireInt(Object? value, String field) {
  if (value is! int) {
    throw FormatException('Expected integer for $field');
  }
  return value;
}

double _requireDouble(Object? value, String field) {
  if (value is! num) {
    throw FormatException('Expected number for $field');
  }
  return value.toDouble();
}

LanguageMode _parseLanguageMode(String value) {
  for (final mode in LanguageMode.values) {
    if (mode.name == value) return mode;
  }
  throw FormatException('Invalid languageMode: $value');
}

ThemeMode _parseThemeMode(String value) {
  for (final mode in ThemeMode.values) {
    if (mode.name == value) return mode;
  }
  throw FormatException('Invalid themeMode: $value');
}

DayKind _parseDayKind(String value) {
  for (final kind in DayKind.values) {
    if (kind.name == value) return kind;
  }
  throw FormatException('Invalid day kind: $value');
}

TrainingTime _parseTrainingTime(String value) {
  for (final time in TrainingTime.values) {
    if (time.id == value) return time;
  }
  throw FormatException('Invalid training time: $value');
}

MealType _parseMealType(String value) {
  for (final type in MealType.values) {
    if (type.id == value) return type;
  }
  throw FormatException('Invalid meal type: $value');
}

List<BodyPart> _parseBodyParts(List<Object?> raw, String field) {
  final parts = <BodyPart>[];
  for (var i = 0; i < raw.length; i++) {
    final id = _requireString(raw[i], '$field[$i]');
    BodyPart? match;
    for (final part in BodyPart.values) {
      if (part.id == id) {
        match = part;
        break;
      }
    }
    if (match == null) {
      throw FormatException('Invalid bodyPart in $field[$i]: $id');
    }
    parts.add(match);
  }
  return parts;
}
