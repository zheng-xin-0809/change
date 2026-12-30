/// Stable identifiers are persisted; translated display labels live in ARB.
enum LanguageMode { system, zh, en }

enum MealType { breakfast, preWorkout, postWorkout, other }

extension MealTypeId on MealType {
  String get id => switch (this) {
    MealType.breakfast => 'breakfast',
    MealType.preWorkout => 'pre_workout',
    MealType.postWorkout => 'post_workout',
    MealType.other => 'other',
  };
}

enum TrainingTime { afterBreakfast, beforeLunch, afterDinner, beforeDinner }

extension TrainingTimeId on TrainingTime {
  String get id => switch (this) {
    TrainingTime.afterBreakfast => 'after_breakfast',
    TrainingTime.beforeLunch => 'before_lunch',
    TrainingTime.afterDinner => 'after_dinner',
    TrainingTime.beforeDinner => 'before_dinner',
  };
}

enum BodyPart {
  back,
  cardio,
  chest,
  lowerArms,
  lowerLegs,
  neck,
  shoulders,
  upperArms,
  upperLegs,
  waist,
}

extension BodyPartId on BodyPart {
  String get id => switch (this) {
    BodyPart.lowerArms => 'lower_arms',
    BodyPart.lowerLegs => 'lower_legs',
    BodyPart.upperArms => 'upper_arms',
    BodyPart.upperLegs => 'upper_legs',
    _ => name,
  };
}

enum DayKind { training, rest }

/// Calendar dates are local dates, never UTC-midnight timestamps.
String localDateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

class Exercise {
  const Exercise({
    required this.id,
    required this.bodyPart,
    required this.nameZh,
    required this.nameEn,
    required this.instructionsZh,
    required this.instructionsEn,
  });
  final String id;
  final BodyPart bodyPart;
  final String nameZh;
  final String nameEn;
  final List<String> instructionsZh;
  final List<String> instructionsEn;
}

class TrainingPlan {
  const TrainingPlan({
    required this.id,
    required this.name,
    this.active = false,
  });
  final String id;
  final String name; // User input, never translated.
  final bool active;
}

/// Names are user text; cap by Unicode code points, not UTF-16 code units.
String validatedPlanName(String input) {
  final name = input.trim();
  if (name.isEmpty || name.runes.length > 60) {
    throw ArgumentError('Plan names must contain 1 to 60 characters');
  }
  return name;
}

class DaySchedule {
  const DaySchedule({
    required this.kind,
    this.time,
    this.bodyParts = const [],
    this.exerciseIds = const [],
  });
  final DayKind kind;
  final TrainingTime? time;
  final List<BodyPart> bodyParts;
  final List<String> exerciseIds;
}

/// Reject ambiguous/incomplete records before they reach either storage or UI.
void validateSchedule(DaySchedule schedule) {
  if (schedule.kind == DayKind.training) {
    if (schedule.time == null || schedule.bodyParts.isEmpty) {
      throw ArgumentError('Training requires a time and body parts');
    }
  } else if (schedule.time != null ||
      schedule.bodyParts.isNotEmpty ||
      schedule.exerciseIds.isNotEmpty) {
    throw ArgumentError('Rest cannot contain training details');
  }
  if (schedule.bodyParts.toSet().length != schedule.bodyParts.length ||
      schedule.exerciseIds.toSet().length != schedule.exerciseIds.length) {
    throw ArgumentError('Duplicate schedule IDs');
  }
}

DateTime validatedLocalDate(String value) {
  final date = DateTime.tryParse(value);
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) ||
      date == null ||
      localDateKey(date) != value) {
    throw ArgumentError('Expected a valid local date YYYY-MM-DD');
  }
  return date;
}

class PlanDay {
  const PlanDay({
    required this.planId,
    required this.weekday,
    required this.schedule,
  });
  final String planId;
  final int weekday; // ISO weekday 1–7.
  final DaySchedule schedule;
}

class DayOverride {
  const DayOverride({required this.date, required this.schedule});
  final String date;
  final DaySchedule schedule;
}

class MealEntry {
  const MealEntry({
    required this.id,
    required this.date,
    required this.type,
    required this.foodName,
    required this.carbsG,
    required this.proteinG,
    required this.fatG,
    this.note = '',
  });
  final String id;
  final String date;
  final MealType type;
  final String foodName;
  final double carbsG;
  final double proteinG;
  final double fatG;
  final String note;
}

/// Validates and normalizes user-entered meal text and macro grams.
MealEntry validatedMealEntry(MealEntry entry) {
  validatedLocalDate(entry.date);
  final name = entry.foodName.trim();
  final note = entry.note.trim();
  if (name.isEmpty || name.runes.length > 80) {
    throw ArgumentError('Food name must contain 1 to 80 characters');
  }
  if (note.runes.length > 200) {
    throw ArgumentError('Meal note must be at most 200 characters');
  }
  for (final value in [entry.carbsG, entry.proteinG, entry.fatG]) {
    if (!value.isFinite || value < 0 || value > 5000) {
      throw ArgumentError('Macro grams must be between 0 and 5000');
    }
  }
  return MealEntry(
    id: entry.id.trim(),
    date: entry.date,
    type: entry.type,
    foodName: name,
    carbsG: entry.carbsG,
    proteinG: entry.proteinG,
    fatG: entry.fatG,
    note: note,
  );
}

class WeightEntry {
  const WeightEntry({required this.date, required this.kilograms});
  final String date;
  final double kilograms;
}

double validatedWeightKg(double value) {
  if (!value.isFinite || value <= 0 || value > 500) {
    throw ArgumentError('Weight must be between 0 and 500 kg');
  }
  return value;
}

class CheckIn {
  const CheckIn({
    required this.date,
    required this.kind,
    required this.bodyParts,
    required this.completedAt,
  });
  final String date;
  final DayKind kind;
  final List<BodyPart>
  bodyParts; // Historical snapshot, not a live plan reference.
  final DateTime completedAt;
}

void validateCheckIn(CheckIn entry) {
  validatedLocalDate(entry.date);
  final recordedDate = localDateKey(entry.completedAt.toLocal());
  if (entry.date.compareTo(recordedDate) > 0 ||
      (entry.kind == DayKind.training && entry.bodyParts.isEmpty) ||
      (entry.kind == DayKind.rest && entry.bodyParts.isNotEmpty) ||
      entry.bodyParts.toSet().length != entry.bodyParts.length) {
    throw ArgumentError('Invalid check-in snapshot');
  }
}

class MealPhoto {
  const MealPhoto({
    required this.id,
    required this.mealEntryId,
    required this.relativePath,
  });
  final String id;
  final String mealEntryId;
  final String relativePath;
}
