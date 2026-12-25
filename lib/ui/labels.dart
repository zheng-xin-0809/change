import 'package:intl/intl.dart';

import '../domain/models.dart';
import '../domain/nutrition_config.dart';
import '../l10n/app_localizations.dart';
import '../services/calculation_service.dart';

String mealLabel(AppLocalizations l, MealType type) => switch (type) {
  MealType.breakfast => l.breakfast,
  MealType.preWorkout => l.preWorkout,
  MealType.postWorkout => l.postWorkout,
  MealType.other => l.otherMeal,
};
String timeLabel(AppLocalizations l, TrainingTime time) => switch (time) {
  TrainingTime.afterBreakfast => l.afterBreakfast,
  TrainingTime.beforeLunch => l.beforeLunch,
  TrainingTime.afterDinner => l.afterDinner,
  TrainingTime.beforeDinner => l.beforeDinner,
};
String bodyPartLabel(AppLocalizations l, BodyPart part) => switch (part) {
  BodyPart.back => l.bodyBack,
  BodyPart.cardio => l.bodyCardio,
  BodyPart.chest => l.bodyChest,
  BodyPart.lowerArms => l.bodyLowerArms,
  BodyPart.lowerLegs => l.bodyLowerLegs,
  BodyPart.neck => l.bodyNeck,
  BodyPart.shoulders => l.bodyShoulders,
  BodyPart.upperArms => l.bodyUpperArms,
  BodyPart.upperLegs => l.bodyUpperLegs,
  BodyPart.waist => l.bodyWaist,
};

String weekdayLabel(AppLocalizations l, int weekday) => switch (weekday) {
  1 => l.weekdayMonday,
  2 => l.weekdayTuesday,
  3 => l.weekdayWednesday,
  4 => l.weekdayThursday,
  5 => l.weekdayFriday,
  6 => l.weekdaySaturday,
  7 => l.weekdaySunday,
  _ => throw ArgumentError('Invalid weekday'),
};

String calendarWeekdayLabel(AppLocalizations l, int weekday) => [
  l.calendarMon,
  l.calendarTue,
  l.calendarWed,
  l.calendarThu,
  l.calendarFri,
  l.calendarSat,
  l.calendarSun,
][weekday - 1];

String scheduleLabel(AppLocalizations l, DaySchedule? schedule) {
  if (schedule == null) return l.scheduleUnset;
  if (schedule.kind == DayKind.rest) return l.kindRest;
  return '${l.kindTraining} · ${timeLabel(l, schedule.time!)}\n'
      '${schedule.bodyParts.map((part) => bodyPartLabel(l, part)).join(', ')}';
}

String checkInLabel(AppLocalizations l, CheckIn entry) =>
    entry.kind == DayKind.rest
    ? l.checkedRest
    : '${l.checkedTraining}\n${entry.bodyParts.map((part) => bodyPartLabel(l, part)).join(', ')}';

String scenarioLabel(AppLocalizations l, AllocationScenario scenario) =>
    switch (scenario) {
      AllocationScenario.afterBreakfast => l.afterBreakfast,
      AllocationScenario.beforeLunch => l.beforeLunch,
      AllocationScenario.beforeDinner => l.beforeDinner,
      AllocationScenario.afterDinner => l.afterDinner,
      AllocationScenario.rest => l.kindRest,
    };

String formatMacroNumber(AppLocalizations l, double value) =>
    NumberFormat('0.#', l.localeName).format(value);

String macrosSummaryLabel(AppLocalizations l, MacroTargets targets) =>
    l.macrosSummary(
      formatMacroNumber(l, targets.carbsG),
      formatMacroNumber(l, targets.proteinG),
      formatMacroNumber(l, targets.fatG),
    );

String caloriesSummaryLabel(AppLocalizations l, MacroTargets targets) =>
    l.dailyTargetSummary(
      NumberFormat('0', l.localeName).format(targets.calories.round()),
    );
