import 'package:flutter_test/flutter_test.dart';
import 'package:fit_notes/domain/models.dart';
import 'package:fit_notes/domain/nutrition_config.dart';
import 'package:fit_notes/services/calculation_service.dart';

void main() {
  const service = ConfigurableCalculationService();

  test('default config validates and round-trips through JSON', () {
    final encoded = NutritionConfig.defaults.encode();
    final decoded = NutritionConfig.tryDecode(encoded);
    expect(decoded, NutritionConfig.defaults);
    expect(NutritionConfig.tryDecode('not-json'), isNull);
    expect(NutritionConfig.tryDecode('{}'), isNull);
  });

  test(
    'training day and rest day compute different daily and meal targets',
    () {
      final config = NutritionConfig.defaults;
      const beforeLunch = DaySchedule(
        kind: DayKind.training,
        time: TrainingTime.beforeLunch,
        bodyParts: [BodyPart.chest],
      );
      const afterBreakfast = DaySchedule(
        kind: DayKind.training,
        time: TrainingTime.afterBreakfast,
        bodyParts: [BodyPart.chest],
      );
      const rest = DaySchedule(kind: DayKind.rest);

      final lunchResult = service.calculateForSchedule(
        weightKg: 70,
        schedule: beforeLunch,
        config: config,
      );
      expect(lunchResult.daily.carbsG, 210);
      expect(lunchResult.daily.proteinG, 140);
      expect(lunchResult.daily.fatG, 56);
      expect(lunchResult.meals[MealType.breakfast]!.carbsG, 52.5);
      expect(lunchResult.meals[MealType.preWorkout]!.carbsG, 52.5);
      expect(lunchResult.meals[MealType.postWorkout]!.carbsG, 73.5);
      expect(lunchResult.meals[MealType.other]!.carbsG, 31.5);

      final breakfastResult = service.calculateForSchedule(
        weightKg: 70,
        schedule: afterBreakfast,
        config: config,
      );
      expect(breakfastResult.daily.carbsG, lunchResult.daily.carbsG);
      expect(
        breakfastResult.meals[MealType.breakfast]!.carbsG,
        isNot(lunchResult.meals[MealType.breakfast]!.carbsG),
      );

      final restResult = service.calculateForSchedule(
        weightKg: 70,
        schedule: rest,
        config: config,
      );
      expect(restResult.daily.carbsG, 140);
      expect(restResult.daily.proteinG, 140);
      expect(restResult.daily.fatG, 63);
      expect(restResult.meals[MealType.preWorkout]!.isZero, isTrue);
      expect(restResult.meals[MealType.postWorkout]!.isZero, isTrue);
      expect(restResult.meals[MealType.breakfast]!.carbsG, 49);
      expect(restResult.meals[MealType.other]!.carbsG, 91);
    },
  );

  test(
    'CalculationService async contract works with WeightMacroInput',
    () async {
      expect(service.isAvailable, isTrue);
      final result = await service.calculate(
        WeightMacroInput(weightKg: 60, config: NutritionConfig.defaults),
        TrainingTime.beforeDinner,
      );
      expect(result.daily.carbsG, 180);
      expect(result.daily.proteinG, 120);
      expect(result.daily.fatG, 48);
    },
  );

  test('invalid rates, weights and splits are rejected', () {
    expect(
      () => const MacroRates(
        carbsPerKg: -1,
        proteinPerKg: 2,
        fatPerKg: 1,
      ).validate(),
      throwsArgumentError,
    );
    expect(
      () => MealSplit(const {
        MealType.breakfast: MealShare(
          carbsPercent: 50,
          proteinPercent: 25,
          fatPercent: 25,
        ),
        MealType.preWorkout: MealShare(
          carbsPercent: 25,
          proteinPercent: 25,
          fatPercent: 25,
        ),
        MealType.postWorkout: MealShare(
          carbsPercent: 20,
          proteinPercent: 25,
          fatPercent: 25,
        ),
        MealType.other: MealShare(
          carbsPercent: 25,
          proteinPercent: 25,
          fatPercent: 25,
        ),
      }).validate(),
      throwsArgumentError,
    );
    expect(
      () => service.calculateForSchedule(
        weightKg: 0,
        schedule: const DaySchedule(kind: DayKind.rest),
        config: NutritionConfig.defaults,
      ),
      throwsArgumentError,
    );
  });
}
