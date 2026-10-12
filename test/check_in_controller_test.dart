import 'package:flutter_test/flutter_test.dart';
import 'package:fit_notes/domain/models.dart';
import 'package:fit_notes/ui/app_controller.dart';

import 'test_support.dart';

void main() {
  test('check-ins survive plan deletion, duplicates and restart', () async {
    final records = MemoryRecordStore();
    final clock = DateTime(2026, 10, 12, 10);
    AppController create() => AppController(
      languageStore: MemoryLanguageStore(),
      accentStore: MemoryAccentStore(),
      records: records,
      now: () => clock,
    );
    final controller = create();
    await controller.initialize();
    await controller.createPlan('用户计划');
    final parts = [BodyPart.chest, BodyPart.upperArms];
    await controller.saveWeeklySchedule(
      1,
      DaySchedule(
        kind: DayKind.training,
        time: TrainingTime.beforeLunch,
        bodyParts: parts,
      ),
    );
    await controller.completeDate('2026-10-05');
    final original = controller.checkInFor('2026-10-05')!;
    parts.clear();
    expect(original.bodyParts, [BodyPart.chest, BodyPart.upperArms]);
    expect(() => original.bodyParts.clear(), throwsUnsupportedError);
    await controller.saveDateSchedule(
      '2026-10-05',
      const DaySchedule(kind: DayKind.rest),
    );
    await controller.completeDate('2026-10-05');
    expect(identical(controller.checkInFor('2026-10-05'), original), isTrue);
    await controller.deletePlan(controller.activePlan!.id);
    final restarted = create();
    await restarted.initialize();
    expect(restarted.checkIns, hasLength(1));
    expect(restarted.checkInFor('2026-10-05')!.kind, DayKind.training);
    await restarted.removeCheckIn('2026-10-05');
    await restarted.completeDate('2026-10-05');
    expect(restarted.checkInFor('2026-10-05')!.kind, DayKind.rest);
    controller.dispose();
    restarted.dispose();
  });
}
