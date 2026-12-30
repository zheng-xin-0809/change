import 'models.dart';

enum PlanTemplateId { ppl, upperLower, threeDay }

class PlanTemplate {
  const PlanTemplate({required this.id, required this.days});

  final PlanTemplateId id;
  final Map<int, DaySchedule> days;
}

DaySchedule _trainingDay(TrainingTime time, List<BodyPart> bodyParts) =>
    DaySchedule(
      kind: DayKind.training,
      time: time,
      bodyParts: List<BodyPart>.unmodifiable(bodyParts),
    );

const DaySchedule _restDay = DaySchedule(kind: DayKind.rest);

/// Builds a validated 7-day (ISO weekday 1–7) weekly split schedule for [id].
Map<int, DaySchedule> buildWeeklyTemplate(
  PlanTemplateId id, {
  TrainingTime time = TrainingTime.beforeDinner,
}) {
  return switch (id) {
    PlanTemplateId.ppl => {
      DateTime.monday: _trainingDay(time, const [
        BodyPart.chest,
        BodyPart.shoulders,
        BodyPart.upperArms,
      ]),
      DateTime.tuesday: _trainingDay(time, const [
        BodyPart.back,
        BodyPart.upperArms,
      ]),
      DateTime.wednesday: _trainingDay(time, const [
        BodyPart.upperLegs,
        BodyPart.lowerLegs,
        BodyPart.waist,
      ]),
      DateTime.thursday: _trainingDay(time, const [
        BodyPart.chest,
        BodyPart.shoulders,
        BodyPart.upperArms,
      ]),
      DateTime.friday: _trainingDay(time, const [
        BodyPart.back,
        BodyPart.lowerArms,
      ]),
      DateTime.saturday: _trainingDay(time, const [
        BodyPart.upperLegs,
        BodyPart.lowerLegs,
        BodyPart.cardio,
      ]),
      DateTime.sunday: _restDay,
    },
    PlanTemplateId.upperLower => {
      DateTime.monday: _trainingDay(time, const [
        BodyPart.chest,
        BodyPart.back,
        BodyPart.shoulders,
        BodyPart.upperArms,
      ]),
      DateTime.tuesday: _trainingDay(time, const [
        BodyPart.upperLegs,
        BodyPart.lowerLegs,
        BodyPart.waist,
      ]),
      DateTime.wednesday: _restDay,
      DateTime.thursday: _trainingDay(time, const [
        BodyPart.chest,
        BodyPart.back,
        BodyPart.shoulders,
        BodyPart.upperArms,
      ]),
      DateTime.friday: _trainingDay(time, const [
        BodyPart.upperLegs,
        BodyPart.lowerLegs,
        BodyPart.cardio,
      ]),
      DateTime.saturday: _restDay,
      DateTime.sunday: _restDay,
    },
    PlanTemplateId.threeDay => {
      DateTime.monday: _trainingDay(time, const [
        BodyPart.chest,
        BodyPart.shoulders,
        BodyPart.upperArms,
      ]),
      DateTime.tuesday: _restDay,
      DateTime.wednesday: _trainingDay(time, const [
        BodyPart.back,
        BodyPart.waist,
      ]),
      DateTime.thursday: _restDay,
      DateTime.friday: _trainingDay(time, const [
        BodyPart.upperLegs,
        BodyPart.lowerLegs,
        BodyPart.cardio,
      ]),
      DateTime.saturday: _restDay,
      DateTime.sunday: _restDay,
    },
  };
}

final List<PlanTemplate> weeklyPlanTemplates = List<PlanTemplate>.unmodifiable([
  PlanTemplate(
    id: PlanTemplateId.ppl,
    days: Map<int, DaySchedule>.unmodifiable(
      buildWeeklyTemplate(PlanTemplateId.ppl),
    ),
  ),
  PlanTemplate(
    id: PlanTemplateId.upperLower,
    days: Map<int, DaySchedule>.unmodifiable(
      buildWeeklyTemplate(PlanTemplateId.upperLower),
    ),
  ),
  PlanTemplate(
    id: PlanTemplateId.threeDay,
    days: Map<int, DaySchedule>.unmodifiable(
      buildWeeklyTemplate(PlanTemplateId.threeDay),
    ),
  ),
]);
