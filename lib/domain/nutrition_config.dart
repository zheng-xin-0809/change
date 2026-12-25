import 'dart:convert';

import 'models.dart';

/// Scenario key for meal macro distribution: four training times plus rest day.
enum AllocationScenario {
  afterBreakfast,
  beforeLunch,
  beforeDinner,
  afterDinner,
  rest,
}

extension AllocationScenarioId on AllocationScenario {
  String get id => switch (this) {
    AllocationScenario.afterBreakfast => TrainingTime.afterBreakfast.id,
    AllocationScenario.beforeLunch => TrainingTime.beforeLunch.id,
    AllocationScenario.beforeDinner => TrainingTime.beforeDinner.id,
    AllocationScenario.afterDinner => TrainingTime.afterDinner.id,
    AllocationScenario.rest => 'rest',
  };

  static AllocationScenario fromSchedule(DaySchedule schedule) {
    if (schedule.kind == DayKind.rest) return AllocationScenario.rest;
    return fromTrainingTime(schedule.time!);
  }

  static AllocationScenario fromTrainingTime(TrainingTime time) =>
      switch (time) {
        TrainingTime.afterBreakfast => AllocationScenario.afterBreakfast,
        TrainingTime.beforeLunch => AllocationScenario.beforeLunch,
        TrainingTime.beforeDinner => AllocationScenario.beforeDinner,
        TrainingTime.afterDinner => AllocationScenario.afterDinner,
      };
}

/// Daily macro targets expressed as grams per kilogram of body weight.
class MacroRates {
  const MacroRates({
    required this.carbsPerKg,
    required this.proteinPerKg,
    required this.fatPerKg,
  });

  final double carbsPerKg;
  final double proteinPerKg;
  final double fatPerKg;

  void validate() {
    for (final value in [carbsPerKg, proteinPerKg, fatPerKg]) {
      if (!value.isFinite || value < 0 || value > 20) {
        throw ArgumentError('Macro rate must be between 0 and 20 g/kg');
      }
    }
  }

  Map<String, Object?> toJson() => {
    'carbs': carbsPerKg,
    'protein': proteinPerKg,
    'fat': fatPerKg,
  };

  static MacroRates fromJson(Map<String, Object?> json) {
    final rates = MacroRates(
      carbsPerKg: (json['carbs'] as num).toDouble(),
      proteinPerKg: (json['protein'] as num).toDouble(),
      fatPerKg: (json['fat'] as num).toDouble(),
    );
    rates.validate();
    return rates;
  }

  @override
  bool operator ==(Object other) =>
      other is MacroRates &&
      carbsPerKg == other.carbsPerKg &&
      proteinPerKg == other.proteinPerKg &&
      fatPerKg == other.fatPerKg;

  @override
  int get hashCode => Object.hash(carbsPerKg, proteinPerKg, fatPerKg);
}

/// Percentage share (0–100) of daily macros assigned to one meal.
class MealShare {
  const MealShare({
    required this.carbsPercent,
    required this.proteinPercent,
    required this.fatPercent,
  });

  final int carbsPercent;
  final int proteinPercent;
  final int fatPercent;

  void validate() {
    for (final value in [carbsPercent, proteinPercent, fatPercent]) {
      if (value < 0 || value > 100) {
        throw ArgumentError('Meal share percent must be 0..100');
      }
    }
  }

  Map<String, Object?> toJson() => {
    'carbs': carbsPercent,
    'protein': proteinPercent,
    'fat': fatPercent,
  };

  static MealShare fromJson(Map<String, Object?> json) {
    final share = MealShare(
      carbsPercent: (json['carbs'] as num).round(),
      proteinPercent: (json['protein'] as num).round(),
      fatPercent: (json['fat'] as num).round(),
    );
    share.validate();
    return share;
  }

  @override
  bool operator ==(Object other) =>
      other is MealShare &&
      carbsPercent == other.carbsPercent &&
      proteinPercent == other.proteinPercent &&
      fatPercent == other.fatPercent;

  @override
  int get hashCode => Object.hash(carbsPercent, proteinPercent, fatPercent);
}

/// Complete four-meal percentage split for one scenario. Each macro sums to 100.
class MealSplit {
  MealSplit(Map<MealType, MealShare> shares)
    : shares = Map.unmodifiable(shares);

  final Map<MealType, MealShare> shares;

  MealShare forMeal(MealType type) =>
      shares[type] ??
      const MealShare(carbsPercent: 0, proteinPercent: 0, fatPercent: 0);

  int get carbsTotal =>
      MealType.values.fold(0, (sum, type) => sum + forMeal(type).carbsPercent);
  int get proteinTotal => MealType.values.fold(
    0,
    (sum, type) => sum + forMeal(type).proteinPercent,
  );
  int get fatTotal =>
      MealType.values.fold(0, (sum, type) => sum + forMeal(type).fatPercent);

  void validate() {
    for (final type in MealType.values) {
      if (!shares.containsKey(type)) {
        throw ArgumentError('Missing meal share for ${type.id}');
      }
      shares[type]!.validate();
    }
    if (carbsTotal != 100 || proteinTotal != 100 || fatTotal != 100) {
      throw ArgumentError('Each macro split must sum to 100%');
    }
  }

  Map<String, Object?> toJson() => {
    for (final type in MealType.values) type.id: forMeal(type).toJson(),
  };

  static MealSplit fromJson(Map<String, Object?> json) {
    final map = <MealType, MealShare>{};
    for (final type in MealType.values) {
      map[type] = MealShare.fromJson(
        Map<String, Object?>.from(json[type.id] as Map),
      );
    }
    final split = MealSplit(map);
    split.validate();
    return split;
  }

  @override
  bool operator ==(Object other) {
    if (other is! MealSplit) return false;
    for (final type in MealType.values) {
      if (forMeal(type) != other.forMeal(type)) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hashAll(MealType.values.map((type) => forMeal(type)));
}

/// User-editable nutrition formula parameters and per-scenario meal splits.
class NutritionConfig {
  NutritionConfig({
    required this.trainingRates,
    required this.restRates,
    required Map<AllocationScenario, MealSplit> splits,
  }) : splits = Map.unmodifiable(splits);

  final MacroRates trainingRates;
  final MacroRates restRates;
  final Map<AllocationScenario, MealSplit> splits;

  static final NutritionConfig defaults = NutritionConfig(
    trainingRates: const MacroRates(
      carbsPerKg: 3.0,
      proteinPerKg: 2.0,
      fatPerKg: 0.8,
    ),
    restRates: const MacroRates(
      carbsPerKg: 2.0,
      proteinPerKg: 2.0,
      fatPerKg: 0.9,
    ),
    splits: {
      AllocationScenario.afterBreakfast: MealSplit(const {
        MealType.breakfast: MealShare(
          carbsPercent: 30,
          proteinPercent: 25,
          fatPercent: 25,
        ),
        MealType.preWorkout: MealShare(
          carbsPercent: 15,
          proteinPercent: 15,
          fatPercent: 10,
        ),
        MealType.postWorkout: MealShare(
          carbsPercent: 35,
          proteinPercent: 30,
          fatPercent: 20,
        ),
        MealType.other: MealShare(
          carbsPercent: 20,
          proteinPercent: 30,
          fatPercent: 45,
        ),
      }),
      AllocationScenario.beforeLunch: MealSplit(const {
        MealType.breakfast: MealShare(
          carbsPercent: 25,
          proteinPercent: 25,
          fatPercent: 30,
        ),
        MealType.preWorkout: MealShare(
          carbsPercent: 25,
          proteinPercent: 20,
          fatPercent: 10,
        ),
        MealType.postWorkout: MealShare(
          carbsPercent: 35,
          proteinPercent: 30,
          fatPercent: 20,
        ),
        MealType.other: MealShare(
          carbsPercent: 15,
          proteinPercent: 25,
          fatPercent: 40,
        ),
      }),
      AllocationScenario.beforeDinner: MealSplit(const {
        MealType.breakfast: MealShare(
          carbsPercent: 20,
          proteinPercent: 25,
          fatPercent: 30,
        ),
        MealType.preWorkout: MealShare(
          carbsPercent: 30,
          proteinPercent: 20,
          fatPercent: 15,
        ),
        MealType.postWorkout: MealShare(
          carbsPercent: 35,
          proteinPercent: 30,
          fatPercent: 20,
        ),
        MealType.other: MealShare(
          carbsPercent: 15,
          proteinPercent: 25,
          fatPercent: 35,
        ),
      }),
      AllocationScenario.afterDinner: MealSplit(const {
        MealType.breakfast: MealShare(
          carbsPercent: 25,
          proteinPercent: 25,
          fatPercent: 35,
        ),
        MealType.preWorkout: MealShare(
          carbsPercent: 30,
          proteinPercent: 25,
          fatPercent: 20,
        ),
        MealType.postWorkout: MealShare(
          carbsPercent: 30,
          proteinPercent: 30,
          fatPercent: 15,
        ),
        MealType.other: MealShare(
          carbsPercent: 15,
          proteinPercent: 20,
          fatPercent: 30,
        ),
      }),
      AllocationScenario.rest: MealSplit(const {
        MealType.breakfast: MealShare(
          carbsPercent: 35,
          proteinPercent: 30,
          fatPercent: 30,
        ),
        MealType.preWorkout: MealShare(
          carbsPercent: 0,
          proteinPercent: 0,
          fatPercent: 0,
        ),
        MealType.postWorkout: MealShare(
          carbsPercent: 0,
          proteinPercent: 0,
          fatPercent: 0,
        ),
        MealType.other: MealShare(
          carbsPercent: 65,
          proteinPercent: 70,
          fatPercent: 70,
        ),
      }),
    },
  );

  MealSplit splitFor(AllocationScenario scenario) =>
      splits[scenario] ?? defaults.splits[scenario]!;

  void validate() {
    trainingRates.validate();
    restRates.validate();
    for (final scenario in AllocationScenario.values) {
      if (!splits.containsKey(scenario)) {
        throw ArgumentError('Missing split for ${scenario.id}');
      }
      splits[scenario]!.validate();
    }
  }

  String encode() => jsonEncode({
    'training': trainingRates.toJson(),
    'rest': restRates.toJson(),
    'splits': {
      for (final scenario in AllocationScenario.values)
        scenario.id: splitFor(scenario).toJson(),
    },
  });

  static NutritionConfig? tryDecode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = Map<String, Object?>.from(jsonDecode(raw) as Map);
      final training = MacroRates.fromJson(
        Map<String, Object?>.from(decoded['training'] as Map),
      );
      final rest = MacroRates.fromJson(
        Map<String, Object?>.from(decoded['rest'] as Map),
      );
      final rawSplits = Map<String, Object?>.from(decoded['splits'] as Map);
      final splits = <AllocationScenario, MealSplit>{};
      for (final scenario in AllocationScenario.values) {
        splits[scenario] = MealSplit.fromJson(
          Map<String, Object?>.from(rawSplits[scenario.id] as Map),
        );
      }
      final config = NutritionConfig(
        trainingRates: training,
        restRates: rest,
        splits: splits,
      );
      config.validate();
      return config;
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) {
    if (other is! NutritionConfig) return false;
    if (trainingRates != other.trainingRates || restRates != other.restRates) {
      return false;
    }
    for (final scenario in AllocationScenario.values) {
      if (splitFor(scenario) != other.splitFor(scenario)) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    trainingRates,
    restRates,
    Object.hashAll(AllocationScenario.values.map(splitFor)),
  );
}
