import '../domain/models.dart';
import '../domain/nutrition_config.dart';

class MacroTargets {
  const MacroTargets({
    required this.carbsG,
    required this.proteinG,
    required this.fatG,
  });
  final double carbsG;
  final double proteinG;
  final double fatG;

  static const zero = MacroTargets(carbsG: 0, proteinG: 0, fatG: 0);

  double get calories => carbsG * 4 + proteinG * 4 + fatG * 9;

  bool get isZero => carbsG == 0 && proteinG == 0 && fatG == 0;

  static double round1(double value) => (value * 10).round() / 10;

  MacroTargets operator +(MacroTargets other) => MacroTargets(
    carbsG: round1(carbsG + other.carbsG),
    proteinG: round1(proteinG + other.proteinG),
    fatG: round1(fatG + other.fatG),
  );

  MacroTargets remainingFrom(MacroTargets logged) => MacroTargets(
    carbsG: carbsG > logged.carbsG ? round1(carbsG - logged.carbsG) : 0,
    proteinG: proteinG > logged.proteinG
        ? round1(proteinG - logged.proteinG)
        : 0,
    fatG: fatG > logged.fatG ? round1(fatG - logged.fatG) : 0,
  );
}

/// A future formula supplies its own explicit input contract. Do not infer
/// required personal fields or equations before the user specifies them.
abstract interface class CalculationInput {}

class WeightMacroInput implements CalculationInput {
  const WeightMacroInput({required this.weightKg, required this.config});
  final double weightKg;
  final NutritionConfig config;
}

class CalculationResult {
  const CalculationResult({required this.daily, required this.meals});
  final MacroTargets daily;
  final Map<MealType, MacroTargets> meals;
}

/// Both the formula and meal allocation are replaceable independently of UI/data.
abstract interface class CalculationService {
  bool get isAvailable;
  Future<CalculationResult> calculate(
    CalculationInput input,
    TrainingTime time,
  );
}

class CalculationNotConfigured implements Exception {}

class PendingCalculationService implements CalculationService {
  const PendingCalculationService();
  @override
  bool get isAvailable => false;
  @override
  Future<CalculationResult> calculate(
    CalculationInput input,
    TrainingTime time,
  ) async {
    throw CalculationNotConfigured();
  }
}

/// Computes daily and four-meal macro targets from user-configurable g/kg
/// rates and scenario-specific meal percentages.
class ConfigurableCalculationService implements CalculationService {
  const ConfigurableCalculationService();

  @override
  bool get isAvailable => true;

  CalculationResult calculateForSchedule({
    required double weightKg,
    required DaySchedule schedule,
    required NutritionConfig config,
  }) {
    validatedWeightKg(weightKg);
    validateSchedule(schedule);
    config.validate();

    final rates = schedule.kind == DayKind.training
        ? config.trainingRates
        : config.restRates;
    final scenario = AllocationScenarioId.fromSchedule(schedule);
    final split = config.splitFor(scenario);

    final dailyCarbs = MacroTargets.round1(weightKg * rates.carbsPerKg);
    final dailyProtein = MacroTargets.round1(weightKg * rates.proteinPerKg);
    final dailyFat = MacroTargets.round1(weightKg * rates.fatPerKg);

    final meals = <MealType, MacroTargets>{};
    for (final meal in MealType.values) {
      final share = split.forMeal(meal);
      meals[meal] = MacroTargets(
        carbsG: MacroTargets.round1(dailyCarbs * share.carbsPercent / 100),
        proteinG: MacroTargets.round1(
          dailyProtein * share.proteinPercent / 100,
        ),
        fatG: MacroTargets.round1(dailyFat * share.fatPercent / 100),
      );
    }

    return CalculationResult(
      daily: MacroTargets(
        carbsG: dailyCarbs,
        proteinG: dailyProtein,
        fatG: dailyFat,
      ),
      meals: Map.unmodifiable(meals),
    );
  }

  @override
  Future<CalculationResult> calculate(
    CalculationInput input,
    TrainingTime time,
  ) async {
    if (input is! WeightMacroInput) {
      throw ArgumentError('Expected WeightMacroInput');
    }
    return calculateForSchedule(
      weightKg: input.weightKg,
      schedule: DaySchedule(
        kind: DayKind.training,
        time: time,
        bodyParts: const [BodyPart.chest],
      ),
      config: input.config,
    );
  }
}
