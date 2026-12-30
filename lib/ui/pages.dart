import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../domain/models.dart';
import '../domain/nutrition_config.dart';
import '../l10n/app_localizations.dart';
import '../services/calculation_service.dart';
import 'accent_color_editor.dart';
import 'app_controller.dart';
import 'app_theme.dart';
import 'labels.dart';
import 'meal_dialog.dart';
import 'motion.dart';
import 'nutrition_config_dialog.dart';
import 'plan_dialog.dart';
import 'schedule_dialog.dart';
import 'visual_widgets.dart';
import 'weight_dialog.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller});
  final AppController controller;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  void _go(int value) {
    if (_index == value) return;
    HapticFeedback.selectionClick();
    setState(() => _index = value);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final titles = [
      l.homeTitle,
      l.plansTitle,
      l.dietTitle,
      l.calendarTitle,
      l.settingsTitle,
    ];
    final labels = [
      l.navHome,
      l.navPlans,
      l.navDiet,
      l.navCalendar,
      l.navSettings,
    ];
    const icons = [
      Icons.home_outlined,
      Icons.fitness_center_outlined,
      Icons.restaurant_outlined,
      Icons.calendar_month_outlined,
      Icons.settings_outlined,
    ];
    const selectedIcons = [
      Icons.home_rounded,
      Icons.fitness_center_rounded,
      Icons.restaurant_rounded,
      Icons.calendar_month_rounded,
      Icons.settings_rounded,
    ];
    final content = switch (_index) {
      0 => HomePage(controller: widget.controller, onNavigate: _go),
      1 => PlansPage(controller: widget.controller),
      2 => DietPage(controller: widget.controller),
      3 => CalendarPage(controller: widget.controller),
      _ => SettingsPage(controller: widget.controller),
    };
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _go(0);
      },
      child: Scaffold(
        appBar: AppBar(
          title: AnimatedSwitcher(
            duration: motionDuration(
              context,
              const Duration(milliseconds: 180),
            ),
            child: Align(
              key: ValueKey('appbar_$_index'),
              alignment: Alignment.centerLeft,
              child: Text(titles[_index]),
            ),
          ),
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: SmoothTabSwitcher(tabIndex: _index, child: content),
            ),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(color: MacroPalette.cardBorder, width: 1),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _go,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            height: 82,
            destinations: List.generate(
              labels.length,
              (i) => NavigationDestination(
                key: ValueKey('nav_$i'),
                icon: Icon(icons[i]),
                selectedIcon: Icon(selectedIcons[i]),
                label: labels[i],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PageList extends StatelessWidget {
  const PageList({super.key, required this.children, this.controller});
  final List<Widget> children;
  final ScrollController? controller;
  @override
  Widget build(BuildContext context) => ListView(
    controller: controller,
    padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
    children: [
      for (var i = 0; i < children.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: FadeSlideIn(order: i, child: children[i]),
        ),
    ],
  );
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.child, this.highlighted = false});
  final Widget child;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final accent = readableAccent(
      Theme.of(context).colorScheme.primary,
      Colors.white,
    );
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: highlighted
              ? accent.withValues(alpha: 0.45)
              : MacroPalette.cardBorder,
          width: highlighted ? 1.5 : 1,
        ),
      ),
      child: Padding(padding: const EdgeInsets.all(20), child: child),
    );
  }
}

class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String title;
  final String body;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = readableAccent(theme.colorScheme.primary, Colors.white);
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: ink, size: 22),
          ),
          const SizedBox(height: 14),
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            body,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

String dateLabel(BuildContext context, DateTime date) =>
    DateFormat.yMMMd(AppLocalizations.of(context).localeName).format(date);

String weightLabel(BuildContext context, double value) {
  final l = AppLocalizations.of(context);
  return l.weightValue(NumberFormat('0.##', l.localeName).format(value));
}

String formatSignedDelta(double delta) {
  final rounded = (delta * 10).round() / 10;
  final sign = rounded > 0 ? '+' : '';
  return '$sign${rounded.toStringAsFixed(1)}';
}

IconData mealIcon(MealType meal) => switch (meal) {
  MealType.breakfast => Icons.wb_sunny_outlined,
  MealType.preWorkout => Icons.bolt_outlined,
  MealType.postWorkout => Icons.local_fire_department_outlined,
  MealType.other => Icons.restaurant_outlined,
};

Color mealAccentColor(MealType meal) => switch (meal) {
  MealType.breakfast => MacroPalette.carbs,
  MealType.preWorkout => MacroPalette.fat,
  MealType.postWorkout => MacroPalette.protein,
  MealType.other => const Color(0xFF475569),
};

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.controller,
    required this.onNavigate,
  });
  final AppController controller;
  final ValueChanged<int> onNavigate;

  Future<void> _completeToday(BuildContext context, String today) async {
    try {
      await controller.completeDate(today);
      HapticFeedback.mediumImpact();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).checkInSaved)),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).checkInFailed)),
      );
    }
  }

  Future<void> _quickSwitchScenario(
    BuildContext context, {
    required DateTime now,
    required String today,
    required DaySchedule? current,
    required AllocationScenario scenario,
  }) async {
    HapticFeedback.selectionClick();
    if (scenario == AllocationScenario.rest) {
      if (current?.kind == DayKind.rest) return;
      try {
        await controller.saveDateSchedule(
          today,
          const DaySchedule(kind: DayKind.rest),
        );
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).scheduleSaved)),
        );
      } catch (_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).saveFailed)),
        );
      }
      return;
    }

    final targetTime = switch (scenario) {
      AllocationScenario.afterBreakfast => TrainingTime.afterBreakfast,
      AllocationScenario.beforeLunch => TrainingTime.beforeLunch,
      AllocationScenario.beforeDinner => TrainingTime.beforeDinner,
      AllocationScenario.afterDinner => TrainingTime.afterDinner,
      AllocationScenario.rest => TrainingTime.beforeLunch,
    };

    if (current != null &&
        current.kind == DayKind.training &&
        current.bodyParts.isNotEmpty) {
      if (current.time == targetTime) return;
      try {
        await controller.saveDateSchedule(
          today,
          DaySchedule(
            kind: DayKind.training,
            time: targetTime,
            bodyParts: current.bodyParts,
            exerciseIds: current.exerciseIds,
          ),
        );
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).scheduleSaved)),
        );
      } catch (_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).saveFailed)),
        );
      }
      return;
    }

    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ScheduleDialog(
        controller: controller,
        title: dateLabel(context, now),
        date: today,
        initial: current,
        presetKind: DayKind.training,
        presetTime: targetTime,
      ),
    );
  }

  Future<void> _restoreToday(BuildContext context, String today) async {
    try {
      await controller.restoreDateSchedule(today);
      HapticFeedback.lightImpact();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).scheduleRestored)),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).saveFailed)),
      );
    }
  }

  Future<void> _quickRecordWeight(BuildContext context, String today) async {
    try {
      final existing = await controller.records.weightFor(today);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => WeightDialog(
          controller: controller,
          date: today,
          existing: existing,
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).loadFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final now = controller.now();
    final today = localDateKey(now);
    final weight = controller.latest;
    final weightDelta = controller.latestWeightDelta;
    final todaySchedule = controller.scheduleForDate(today);
    final todayCheckIn = controller.checkInFor(today);
    final targets = controller.nutritionTargetsForDate(today);
    final todayLogged = controller.mealTotalsForDate(today);
    final streak = controller.currentStreak;
    final monthCounts = controller.monthCheckInCounts(now.year, now.month);
    final currentScenario = todaySchedule == null
        ? null
        : AllocationScenarioId.fromSchedule(todaySchedule);
    final primary = theme.colorScheme.primary;
    final heroFg = textOnAccent(primary);
    final ink = readableAccent(primary, Colors.white);
    final busy =
        controller.savingCheckIn ||
        controller.savingPlan ||
        controller.savingSchedule;

    return PageList(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dateLabel(context, now),
                style: theme.textTheme.labelLarge?.copyWith(color: ink),
              ),
              const SizedBox(height: 6),
              Text(l.homeGreeting, style: theme.textTheme.headlineLarge),
              const SizedBox(height: 4),
              Text(
                l.homeSubtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (streak > 0 || monthCounts.training > 0) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (streak > 0)
                      StatPill(
                        key: const ValueKey('home_streak_pill'),
                        icon: Icons.local_fire_department_rounded,
                        label: l.streakDays(streak),
                        backgroundColor: MacroPalette.carbsSoft,
                        foregroundColor: MacroPalette.carbs,
                      ),
                    if (monthCounts.training > 0)
                      StatPill(
                        icon: Icons.fitness_center_rounded,
                        label: l.monthTrainingCount(monthCounts.training),
                        backgroundColor: MacroPalette.proteinSoft,
                        foregroundColor: MacroPalette.protein,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        HeroAccentCard(
          key: const ValueKey('home_schedule_card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    l.todayScheduleTitle,
                    style: theme.textTheme.titleLarge?.copyWith(color: heroFg),
                  ),
                  if (controller.hasOverride(today))
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: heroFg.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l.dateOverrideLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: heroFg,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              if (controller.activePlan case final plan?) ...[
                const SizedBox(height: 6),
                Text(
                  '${l.currentPlan} · ${plan.name}',
                  key: const ValueKey('home_active_plan'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: heroFg.withValues(alpha: 0.86),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              AnimatedSwitcher(
                duration: motionDuration(
                  context,
                  const Duration(milliseconds: 220),
                ),
                child: Align(
                  key: ValueKey(scheduleLabel(l, todaySchedule)),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    scheduleLabel(l, todaySchedule),
                    style: theme.textTheme.titleMedium?.copyWith(color: heroFg),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                l.quickSwitchSlot,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: heroFg.withValues(alpha: 0.82),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final scenario in AllocationScenario.values)
                    _HeroSlotChip(
                      key: ValueKey('home_slot_${scenario.id}'),
                      label: scenarioLabel(l, scenario),
                      selected: currentScenario == scenario,
                      foreground: heroFg,
                      accent: primary,
                      onTap: busy
                          ? null
                          : () => _quickSwitchScenario(
                              context,
                              now: now,
                              today: today,
                              current: todaySchedule,
                              scenario: scenario,
                            ),
                    ),
                ],
              ),
              if (todayCheckIn != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: heroFg.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(Icons.task_alt_rounded, color: heroFg, size: 18),
                      Text(
                        checkInLabel(l, todayCheckIn),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: heroFg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (todayCheckIn == null && todaySchedule != null)
                    FilledButton.icon(
                      key: const ValueKey('home_complete_checkin'),
                      style: FilledButton.styleFrom(
                        backgroundColor: heroFg,
                        foregroundColor: primary,
                      ),
                      onPressed: busy
                          ? null
                          : () => _completeToday(context, today),
                      icon: const Icon(Icons.task_alt_rounded),
                      label: Text(
                        todaySchedule.kind == DayKind.training
                            ? l.completeTraining
                            : l.completeRest,
                      ),
                    ),
                  OutlinedButton.icon(
                    key: const ValueKey('home_edit_schedule'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: heroFg,
                      side: BorderSide(color: heroFg.withValues(alpha: 0.45)),
                    ),
                    onPressed: busy
                        ? null
                        : () => showDialog<void>(
                            context: context,
                            barrierDismissible: false,
                            builder: (_) => ScheduleDialog(
                              controller: controller,
                              title: dateLabel(context, now),
                              date: today,
                              initial: todaySchedule,
                            ),
                          ),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(l.quickEditToday),
                  ),
                  if (controller.hasOverride(today))
                    TextButton(
                      key: const ValueKey('home_restore_today'),
                      style: TextButton.styleFrom(foregroundColor: heroFg),
                      onPressed: busy
                          ? null
                          : () => _restoreToday(context, today),
                      child: Text(l.restoreWeekly),
                    ),
                ],
              ),
            ],
          ),
        ),
        SectionCard(
          key: const ValueKey('home_nutrition_card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.todayNutritionTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 14),
              if (targets != null) ...[
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    CalorieRingGauge(
                      loggedCalories: todayLogged.calories,
                      targetCalories: targets.daily.calories,
                      centerTitle: NumberFormat(
                        '0',
                        l.localeName,
                      ).format(todayLogged.calories.round()),
                      centerSubtitle: l.kcalUnit,
                      size: 98,
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 160),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            caloriesSummaryLabel(l, targets.daily),
                            style: theme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            macrosSummaryLabel(l, targets.daily),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            todayLogged.calories >=
                                    targets.daily.calories * 0.95
                                ? l.targetReached
                                : l.remainingKcal(
                                    NumberFormat('0', l.localeName).format(
                                      (targets.daily.calories -
                                              todayLogged.calories)
                                          .clamp(0, double.infinity)
                                          .round(),
                                    ),
                                  ),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                MacroSplitBar(targets: targets.daily),
                const SizedBox(height: 14),
                for (final meal in MealType.values)
                  _HomeMealPreviewRow(
                    meal: meal,
                    target: targets.meals[meal]!,
                    logged: controller.mealTotalsForType(today, meal),
                    hasEntries: controller
                        .mealsForDateAndType(today, meal)
                        .isNotEmpty,
                    onTap: () => onNavigate(2),
                  ),
              ] else ...[
                Text(
                  weight == null && todaySchedule == null
                      ? l.nutritionNeedsBoth
                      : weight == null
                      ? l.nutritionNeedsWeight
                      : l.nutritionNeedsSchedule,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const ValueKey('home_open_diet_meals'),
                    onPressed: () => onNavigate(2),
                    icon: const Icon(Icons.restaurant_outlined),
                    label: Text(l.openDietMeals),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('home_edit_formula'),
                    onPressed: () => showDialog<void>(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => NutritionConfigDialog(
                        controller: controller,
                        initialScenario: currentScenario,
                      ),
                    ),
                    icon: const Icon(Icons.tune_rounded),
                    label: Text(l.editFormula),
                  ),
                ],
              ),
            ],
          ),
        ),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatPill(
                    icon: Icons.offline_bolt_outlined,
                    label: l.offlineLabel,
                    backgroundColor: theme.colorScheme.primaryContainer
                        .withValues(alpha: 0.65),
                    foregroundColor: ink,
                  ),
                  if (weightDelta != null)
                    StatPill(
                      icon: weightDelta <= 0
                          ? Icons.trending_down_rounded
                          : Icons.trending_up_rounded,
                      label: l.weightDeltaChange(
                        formatSignedDelta(weightDelta),
                      ),
                      backgroundColor: weightDelta <= 0
                          ? MacroPalette.proteinSoft
                          : MacroPalette.carbsSoft,
                      foregroundColor: weightDelta <= 0
                          ? MacroPalette.protein
                          : MacroPalette.carbs,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.latestWeight,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          weight == null
                              ? l.noWeight
                              : weightLabel(context, weight.kilograms),
                          style: theme.textTheme.headlineSmall,
                        ),
                        if (weight != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            l.recordedOn(
                              dateLabel(context, DateTime.parse(weight.date)),
                            ),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    key: const ValueKey('home_quick_weight'),
                    tooltip: l.recordWeight,
                    onPressed: () => _quickRecordWeight(context, today),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                ],
              ),
              if (controller.weightHistory.length >= 2) ...[
                const SizedBox(height: 14),
                WeightTrendSparkline(entries: controller.weightHistory),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const ValueKey('home_weight'),
                    onPressed: () => onNavigate(2),
                    icon: const Icon(Icons.add),
                    label: Text(l.openDiet),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => onNavigate(1),
                    icon: const Icon(Icons.fitness_center),
                    label: Text(l.openPlans),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeroSlotChip extends StatelessWidget {
  const _HeroSlotChip({
    super.key,
    required this.label,
    required this.selected,
    required this.foreground,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color foreground;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final duration = motionDuration(context, const Duration(milliseconds: 160));
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? foreground : foreground.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? foreground : foreground.withValues(alpha: 0.30),
            ),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: selected ? accent : foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeMealPreviewRow extends StatelessWidget {
  const _HomeMealPreviewRow({
    required this.meal,
    required this.target,
    required this.logged,
    required this.hasEntries,
    required this.onTap,
  });

  final MealType meal;
  final MacroTargets target;
  final MacroTargets logged;
  final bool hasEntries;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final accent = mealAccentColor(meal);
    final done =
        hasEntries &&
        (target.calories <= 0 || logged.calories >= target.calories * 0.9);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TactilePress(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: MacroPalette.canvas,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(mealIcon(meal), size: 18, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(mealLabel(l, meal), style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      macrosSummaryLabel(l, target),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                done ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
                size: 20,
                color: done
                    ? MacroPalette.protein
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PlansPage extends StatelessWidget {
  const PlansPage({super.key, required this.controller});
  final AppController controller;

  void _edit(
    BuildContext context, {
    TrainingPlan? plan,
    bool deleting = false,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          PlanDialog(controller: controller, plan: plan, deleting: deleting),
    );
  }

  Future<void> _activate(BuildContext context, TrainingPlan plan) async {
    try {
      await controller.activatePlan(plan.id);
      HapticFeedback.lightImpact();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).planActivated(plan.name)),
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).planChangeFailed)),
      );
    }
  }

  void _editWeekday(BuildContext context, int weekday) {
    final l = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ScheduleDialog(
        controller: controller,
        title: weekdayLabel(l, weekday),
        weekday: weekday,
        initial: controller.weeklySchedule(weekday),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final ink = readableAccent(theme.colorScheme.primary, Colors.white);
    final todayWeekday = controller.now().weekday;
    final busy = controller.savingPlan || controller.savingSchedule;

    return PageList(
      children: [
        FilledButton.icon(
          key: const ValueKey('create_plan'),
          onPressed: busy ? null : () => _edit(context),
          icon: const Icon(Icons.add),
          label: Text(l.createPlan),
        ),
        Text(
          l.plansHelp,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (controller.savingPlan)
          Semantics(
            label: l.planSaving,
            child: const LinearProgressIndicator(),
          ),
        if (controller.plans.isEmpty)
          InfoCard(
            icon: Icons.fitness_center,
            title: l.noPlansTitle,
            body: l.noPlansBody,
          ),
        for (final plan in controller.plans)
          SectionCard(
            key: ValueKey('plan_${plan.id}'),
            highlighted: plan.active,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(plan.name, style: theme.textTheme.titleLarge),
                const SizedBox(height: 8),
                if (plan.active)
                  StatPill(
                    icon: Icons.check_circle_outline_rounded,
                    label: l.currentPlan,
                    backgroundColor: theme.colorScheme.primaryContainer
                        .withValues(alpha: 0.7),
                    foregroundColor: ink,
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (!plan.active)
                      OutlinedButton(
                        key: ValueKey('activate_${plan.id}'),
                        onPressed: busy ? null : () => _activate(context, plan),
                        child: Text(l.usePlan),
                      ),
                    IconButton(
                      key: ValueKey('rename_${plan.id}'),
                      onPressed: busy ? null : () => _edit(context, plan: plan),
                      tooltip: l.renamePlan,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      key: ValueKey('delete_${plan.id}'),
                      color: theme.colorScheme.error,
                      onPressed: busy
                          ? null
                          : () => _edit(context, plan: plan, deleting: true),
                      tooltip: l.deletePlan,
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ],
            ),
          ),
        if (controller.activePlan != null)
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.weeklyTitle, style: theme.textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                  l.weeklyHelp,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                Text(l.weeklyOverviewTitle, style: theme.textTheme.labelLarge),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var weekday = 1; weekday <= 7; weekday++)
                      _WeekdayMiniPill(
                        key: ValueKey('week_pill_$weekday'),
                        label: calendarWeekdayLabel(l, weekday),
                        schedule: controller.weeklySchedule(weekday),
                        isToday: weekday == todayWeekday,
                        onTap: busy
                            ? null
                            : () => _editWeekday(context, weekday),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                for (var weekday = 1; weekday <= 7; weekday++)
                  _WeekdayListRow(
                    weekday: weekday,
                    schedule: controller.weeklySchedule(weekday),
                    isToday: weekday == todayWeekday,
                    onTap: busy ? null : () => _editWeekday(context, weekday),
                  ),
              ],
            ),
          ),
        InfoCard(
          icon: Icons.menu_book_outlined,
          title: l.bodyPartsTitle,
          body: l.exercisesLater,
        ),
      ],
    );
  }
}

class _WeekdayMiniPill extends StatelessWidget {
  const _WeekdayMiniPill({
    super.key,
    required this.label,
    required this.schedule,
    required this.isToday,
    required this.onTap,
  });

  final String label;
  final DaySchedule? schedule;
  final bool isToday;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isTraining = schedule?.kind == DayKind.training;
    final isRest = schedule?.kind == DayKind.rest;
    final bg = isTraining
        ? theme.colorScheme.primary
        : isRest
        ? MacroPalette.restSoft
        : MacroPalette.canvas;
    final fg = isTraining
        ? textOnAccent(theme.colorScheme.primary)
        : isRest
        ? MacroPalette.rest
        : theme.colorScheme.onSurfaceVariant;

    return TactilePress(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: motionDuration(context, const Duration(milliseconds: 180)),
        width: 40,
        height: 44,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isToday
                ? readableAccent(theme.colorScheme.primary, Colors.white)
                : MacroPalette.cardBorder,
            width: isToday ? 2 : 1,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: fg,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _WeekdayListRow extends StatelessWidget {
  const _WeekdayListRow({
    required this.weekday,
    required this.schedule,
    required this.isToday,
    required this.onTap,
  });

  final int weekday;
  final DaySchedule? schedule;
  final bool isToday;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isTraining = schedule?.kind == DayKind.training;
    final isRest = schedule?.kind == DayKind.rest;
    final iconColor = isTraining
        ? readableAccent(theme.colorScheme.primary, Colors.white)
        : isRest
        ? MacroPalette.rest
        : theme.colorScheme.onSurfaceVariant;

    return ListTile(
      key: ValueKey('weekday_$weekday'),
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: isTraining
              ? theme.colorScheme.primaryContainer.withValues(alpha: 0.7)
              : isRest
              ? MacroPalette.restSoft
              : MacroPalette.canvas,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          isTraining
              ? Icons.fitness_center_rounded
              : isRest
              ? Icons.spa_outlined
              : Icons.remove_circle_outline,
          size: 18,
          color: iconColor,
        ),
      ),
      title: Text(
        weekdayLabel(l, weekday),
        style: isToday
            ? theme.textTheme.titleMedium?.copyWith(
                color: readableAccent(theme.colorScheme.primary, Colors.white),
              )
            : theme.textTheme.titleMedium,
      ),
      subtitle: Text(scheduleLabel(l, schedule)),
      trailing: const Icon(Icons.edit_outlined),
      onTap: onTap,
    );
  }
}

class DietPage extends StatefulWidget {
  const DietPage({super.key, required this.controller});
  final AppController controller;

  @override
  State<DietPage> createState() => _DietPageState();
}

class _DietPageState extends State<DietPage> {
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.controller.now();
  }

  Future<void> _selectDate(DateTime next) async {
    HapticFeedback.selectionClick();
    setState(() => _selectedDate = next);
    try {
      await widget.controller.loadMealsForDate(localDateKey(next));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).loadFailed)),
      );
    }
  }

  Future<void> _recordWeight() async {
    final date = localDateKey(widget.controller.now());
    try {
      final existing = await widget.controller.records.weightFor(date);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => WeightDialog(
          controller: widget.controller,
          date: date,
          existing: existing,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).loadFailed)),
      );
    }
  }

  Future<void> _quickLogTarget(
    String date,
    MealType type,
    MacroTargets target,
  ) async {
    final l = AppLocalizations.of(context);
    try {
      await widget.controller.saveMeal(
        MealEntry(
          id: '',
          date: date,
          type: type,
          foodName: l.onTargetFoodName(mealLabel(l, type)),
          carbsG: target.carbsG,
          proteinG: target.proteinG,
          fatG: target.fatG,
        ),
      );
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.mealSaved)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.saveFailed)));
    }
  }

  Future<void> _deleteMeal(String date, String id) async {
    final l = AppLocalizations.of(context);
    try {
      await widget.controller.deleteMeal(date, id);
      HapticFeedback.lightImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.mealDeleted)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.saveFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final controller = widget.controller;
    final now = controller.now();
    final todayKey = localDateKey(now);
    final date = localDateKey(_selectedDate);
    final isToday = date == todayKey;
    final weight = controller.latest;
    final weightDelta = controller.latestWeightDelta;
    final schedule = controller.scheduleForDate(date);
    final targets = controller.nutritionTargetsForDate(date);
    final dailyLogged = controller.mealTotalsForDate(date);
    final ink = readableAccent(theme.colorScheme.primary, Colors.white);

    return PageList(
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(l.weightTitle, style: theme.textTheme.titleLarge),
                  if (weightDelta != null)
                    StatPill(
                      icon: weightDelta <= 0
                          ? Icons.trending_down_rounded
                          : Icons.trending_up_rounded,
                      label: l.weightDeltaChange(
                        formatSignedDelta(weightDelta),
                      ),
                      backgroundColor: weightDelta <= 0
                          ? MacroPalette.proteinSoft
                          : MacroPalette.carbsSoft,
                      foregroundColor: weightDelta <= 0
                          ? MacroPalette.protein
                          : MacroPalette.carbs,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                weight == null
                    ? l.noWeight
                    : weightLabel(context, weight.kilograms),
                style: theme.textTheme.headlineSmall,
              ),
              if (weight != null) ...[
                const SizedBox(height: 4),
                Text(
                  l.recordedOn(dateLabel(context, DateTime.parse(weight.date))),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (controller.weightHistory.length >= 2) ...[
                const SizedBox(height: 14),
                WeightTrendSparkline(entries: controller.weightHistory),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const ValueKey('record_weight'),
                onPressed: _recordWeight,
                icon: const Icon(Icons.add),
                label: Text(
                  weight?.date == todayKey ? l.editWeight : l.recordWeight,
                ),
              ),
            ],
          ),
        ),
        SectionCard(
          key: const ValueKey('diet_date_bar'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedSwitcher(
                duration: motionDuration(
                  context,
                  const Duration(milliseconds: 180),
                ),
                child: Column(
                  key: ValueKey('diet_date_$date'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dateLabel(context, _selectedDate),
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      scheduleLabel(l, schedule),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('diet_prev_day'),
                    onPressed: () => _selectDate(
                      _selectedDate.subtract(const Duration(days: 1)),
                    ),
                    icon: const Icon(Icons.chevron_left),
                    label: Text(l.previousDay),
                  ),
                  if (!isToday)
                    TextButton(
                      key: const ValueKey('diet_today_button'),
                      onPressed: () => _selectDate(now),
                      child: Text(l.backToToday),
                    ),
                  OutlinedButton.icon(
                    key: const ValueKey('diet_next_day'),
                    onPressed: () =>
                        _selectDate(_selectedDate.add(const Duration(days: 1))),
                    icon: const Icon(Icons.chevron_right),
                    label: Text(l.nextDay),
                  ),
                ],
              ),
            ],
          ),
        ),
        SectionCard(
          key: const ValueKey('diet_nutrition_summary'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.nutritionFormulaTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 14),
              if (targets != null) ...[
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    CalorieRingGauge(
                      loggedCalories: dailyLogged.calories,
                      targetCalories: targets.daily.calories,
                      centerTitle: NumberFormat(
                        '0',
                        l.localeName,
                      ).format(dailyLogged.calories.round()),
                      centerSubtitle: l.kcalUnit,
                      size: 102,
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 160),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            caloriesSummaryLabel(l, targets.daily),
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            dailyLogged.calories >=
                                    targets.daily.calories * 0.95
                                ? l.targetReached
                                : l.remainingKcal(
                                    NumberFormat('0', l.localeName).format(
                                      (targets.daily.calories -
                                              dailyLogged.calories)
                                          .clamp(0, double.infinity)
                                          .round(),
                                    ),
                                  ),
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AnimatedMacroBar(
                  label: l.carbs,
                  valueText: l.loggedVsTarget(
                    formatMacroNumber(l, dailyLogged.carbsG),
                    formatMacroNumber(l, targets.daily.carbsG),
                  ),
                  logged: dailyLogged.carbsG,
                  target: targets.daily.carbsG,
                  color: MacroPalette.carbs,
                  trackColor: MacroPalette.carbsSoft,
                ),
                AnimatedMacroBar(
                  label: l.protein,
                  valueText: l.loggedVsTarget(
                    formatMacroNumber(l, dailyLogged.proteinG),
                    formatMacroNumber(l, targets.daily.proteinG),
                  ),
                  logged: dailyLogged.proteinG,
                  target: targets.daily.proteinG,
                  color: MacroPalette.protein,
                  trackColor: MacroPalette.proteinSoft,
                ),
                AnimatedMacroBar(
                  label: l.fat,
                  valueText: l.loggedVsTarget(
                    formatMacroNumber(l, dailyLogged.fatG),
                    formatMacroNumber(l, targets.daily.fatG),
                  ),
                  logged: dailyLogged.fatG,
                  target: targets.daily.fatG,
                  color: MacroPalette.fat,
                  trackColor: MacroPalette.fatSoft,
                ),
              ] else ...[
                Text(
                  weight == null && schedule == null
                      ? l.nutritionNeedsBoth
                      : weight == null
                      ? l.nutritionNeedsWeight
                      : l.nutritionNeedsSchedule,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey('edit_nutrition_config'),
                onPressed: () => showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => NutritionConfigDialog(
                    controller: controller,
                    initialScenario: schedule == null
                        ? null
                        : AllocationScenarioId.fromSchedule(schedule),
                  ),
                ),
                icon: const Icon(Icons.tune_rounded),
                label: Text(l.editFormula),
              ),
            ],
          ),
        ),
        Text(l.dailyMeals, style: theme.textTheme.titleLarge),
        for (final meal in MealType.values)
          _MealSectionCard(
            meal: meal,
            date: date,
            entries: controller.mealsForDateAndType(date, meal),
            logged: controller.mealTotalsForType(date, meal),
            target: targets?.meals[meal],
            busy: controller.savingMeal,
            onAdd: () => showDialog<void>(
              context: context,
              barrierDismissible: false,
              builder: (_) => MealDialog(
                controller: controller,
                date: date,
                type: meal,
                target: targets?.meals[meal],
              ),
            ),
            onEdit: (entry) => showDialog<void>(
              context: context,
              barrierDismissible: false,
              builder: (_) => MealDialog(
                controller: controller,
                date: date,
                type: meal,
                existing: entry,
                target: targets?.meals[meal],
              ),
            ),
            onDelete: (entry) => _deleteMeal(date, entry.id),
            onQuickLog:
                targets?.meals[meal] != null && !targets!.meals[meal]!.isZero
                ? () => _quickLogTarget(date, meal, targets.meals[meal]!)
                : null,
          ),
      ],
    );
  }
}

class _MealSectionCard extends StatelessWidget {
  const _MealSectionCard({
    required this.meal,
    required this.date,
    required this.entries,
    required this.logged,
    required this.target,
    required this.busy,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onQuickLog,
  });

  final MealType meal;
  final String date;
  final List<MealEntry> entries;
  final MacroTargets logged;
  final MacroTargets? target;
  final bool busy;
  final VoidCallback onAdd;
  final ValueChanged<MealEntry> onEdit;
  final ValueChanged<MealEntry> onDelete;
  final VoidCallback? onQuickLog;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final accent = mealAccentColor(meal);
    final goalMet =
        target != null &&
        !target!.isZero &&
        logged.calories >= target!.calories * 0.95;

    return SectionCard(
      key: ValueKey('meal_card_${meal.id}'),
      highlighted: goalMet,
      child: AnimatedSize(
        duration: motionDuration(context, const Duration(milliseconds: 220)),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(mealIcon(meal), color: accent, size: 19),
                ),
                Text(mealLabel(l, meal), style: theme.textTheme.titleMedium),
                if (goalMet)
                  StatPill(
                    icon: Icons.check_circle_rounded,
                    label: l.targetReached,
                    backgroundColor: MacroPalette.proteinSoft,
                    foregroundColor: MacroPalette.protein,
                  ),
              ],
            ),
            if (target != null) ...[
              const SizedBox(height: 10),
              Text(
                '${l.targetLabel}: ${macrosSummaryLabel(l, target!)}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (!target!.isZero) ...[
                const SizedBox(height: 6),
                MacroSplitBar(targets: target!, height: 6),
              ],
            ],
            if (entries.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '${l.loggedLabel}: ${macrosSummaryLabel(l, logged)}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              for (final entry in entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: MacroPalette.canvas,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      key: ValueKey('meal_entry_${entry.id}'),
                      contentPadding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
                      title: Text(
                        entry.foodName,
                        style: theme.textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        entry.note.isEmpty
                            ? macrosSummaryLabel(
                                l,
                                MacroTargets(
                                  carbsG: entry.carbsG,
                                  proteinG: entry.proteinG,
                                  fatG: entry.fatG,
                                ),
                              )
                            : '${macrosSummaryLabel(l, MacroTargets(carbsG: entry.carbsG, proteinG: entry.proteinG, fatG: entry.fatG))}\n${entry.note}',
                      ),
                      onTap: busy ? null : () => onEdit(entry),
                      trailing: IconButton(
                        key: ValueKey('delete_meal_${entry.id}'),
                        tooltip: l.deleteMeal,
                        onPressed: busy ? null : () => onDelete(entry),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ),
                  ),
                ),
            ] else ...[
              const SizedBox(height: 8),
              Text(
                l.noMealEntries,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: ValueKey('add_meal_${meal.id}'),
                  onPressed: busy ? null : onAdd,
                  icon: const Icon(Icons.add),
                  label: Text(l.addMeal),
                ),
                if (onQuickLog != null)
                  FilledButton.tonalIcon(
                    key: ValueKey('quick_log_${meal.id}'),
                    onPressed: busy ? null : onQuickLog,
                    icon: const Icon(Icons.check),
                    label: Text(l.quickLogTarget),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key, required this.controller});
  final AppController controller;
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  final _scroll = ScrollController();
  final _detailKey = GlobalKey();
  late DateTime _selected;
  late DateTime _focused;

  @override
  void initState() {
    super.initState();
    _selected = widget.controller.now();
    _focused = _selected;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _showHistory(CheckIn entry) {
    HapticFeedback.selectionClick();
    setState(() {
      _selected = DateTime.parse(entry.date);
      _focused = _selected;
    });
    _scroll.jumpTo(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final detail = _detailKey.currentContext;
      if (detail != null) Scrollable.ensureVisible(detail);
    });
  }

  Future<void> _complete(String date) async {
    try {
      await widget.controller.completeDate(date);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).checkInSaved)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).checkInFailed)),
      );
    }
  }

  Future<void> _remove(String date) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(l.removeCheckIn),
          content: Text(l.removeCheckInBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.cancel),
            ),
            FilledButton(
              key: const ValueKey('confirm_remove_checkin'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.removeCheckIn),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.controller.removeCheckIn(date);
      HapticFeedback.lightImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).checkInRemoved)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).checkInFailed)),
      );
    }
  }

  Future<void> _restore(String date) async {
    try {
      await widget.controller.restoreDateSchedule(date);
      HapticFeedback.lightImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).scheduleRestored)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).saveFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final controller = widget.controller;
    final date = localDateKey(_selected);
    final overridden = controller.hasOverride(date);
    final schedule = controller.scheduleForDate(date);
    final entry = controller.checkInFor(date);
    final future = date.compareTo(localDateKey(controller.now())) > 0;
    final busy =
        controller.savingCheckIn ||
        controller.savingPlan ||
        controller.savingSchedule;
    final monthly = controller.checkIns.where((item) {
      final day = DateTime.parse(item.date);
      return day.year == _focused.year && day.month == _focused.month;
    }).toList()..sort((a, b) => b.date.compareTo(a.date));
    final monthCounts = controller.monthCheckInCounts(
      _focused.year,
      _focused.month,
    );
    final streak = controller.currentStreak;

    return PageList(
      controller: _scroll,
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatPill(
                    key: const ValueKey('calendar_month_training'),
                    icon: Icons.fitness_center_rounded,
                    label: l.monthTrainingCount(monthCounts.training),
                    backgroundColor: MacroPalette.proteinSoft,
                    foregroundColor: MacroPalette.protein,
                  ),
                  StatPill(
                    key: const ValueKey('calendar_month_rest'),
                    icon: Icons.spa_outlined,
                    label: l.monthRestCount(monthCounts.rest),
                    backgroundColor: MacroPalette.restSoft,
                    foregroundColor: MacroPalette.rest,
                  ),
                  if (streak > 0)
                    StatPill(
                      icon: Icons.local_fire_department_rounded,
                      label: l.streakDays(streak),
                      backgroundColor: MacroPalette.carbsSoft,
                      foregroundColor: MacroPalette.carbs,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TableCalendar<CheckIn>(
                locale: l.localeName,
                firstDay: DateTime(2000),
                lastDay: DateTime(2100, 12, 31),
                focusedDay: _focused,
                currentDay: controller.now(),
                startingDayOfWeek: StartingDayOfWeek.monday,
                rowHeight: 58,
                daysOfWeekHeight: 36,
                availableGestures: AvailableGestures.horizontalSwipe,
                headerStyle: const HeaderStyle(
                  formatButtonVisible: false,
                  titleCentered: true,
                ),
                selectedDayPredicate: (day) => isSameDay(day, _selected),
                onDaySelected: (selected, focused) {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _selected = selected;
                    _focused = focused;
                  });
                },
                onPageChanged: (focused) => setState(() => _focused = focused),
                eventLoader: (day) => [
                  ?controller.checkInFor(localDateKey(day)),
                ],
                calendarStyle: CalendarStyle(
                  selectedDecoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                  selectedTextStyle: TextStyle(
                    color: theme.colorScheme.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  todayDecoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  todayTextStyle: TextStyle(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                calendarBuilders: CalendarBuilders(
                  dowBuilder: (context, day) => Center(
                    child: Semantics(
                      label: weekdayLabel(l, day.weekday),
                      excludeSemantics: true,
                      child: Text(
                        calendarWeekdayLabel(l, day.weekday),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  markerBuilder: (context, day, events) {
                    if (events.isEmpty) return null;
                    final item = events.single;
                    final selected = isSameDay(day, _selected);
                    final color = selected
                        ? theme.colorScheme.onPrimary
                        : readableAccent(
                            theme.colorScheme.primary,
                            Colors.white,
                          );
                    return Positioned(
                      bottom: 6,
                      child: Semantics(
                        label: checkInLabel(l, item),
                        child: Container(
                          key: ValueKey('checkin_marker_${item.date}'),
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: item.kind == DayKind.training ? color : null,
                            border: Border.all(color: color, width: 1.5),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  Text(l.calendarTrainingLegend),
                  Text(l.calendarRestLegend),
                ],
              ),
            ],
          ),
        ),
        SectionCard(
          key: _detailKey,
          highlighted: entry != null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dateLabel(context, _selected),
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(l.checkInTitle, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              AnimatedSwitcher(
                duration: motionDuration(
                  context,
                  const Duration(milliseconds: 220),
                ),
                child: entry != null
                    ? Column(
                        key: ValueKey('checked_$date'),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            checkInLabel(l, entry),
                            key: const ValueKey('selected_checkin'),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l.checkInHistoryHelp,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextButton.icon(
                            key: const ValueKey('remove_checkin'),
                            onPressed: busy ? null : () => _remove(date),
                            icon: const Icon(Icons.undo),
                            label: Text(l.removeCheckIn),
                          ),
                        ],
                      )
                    : Column(
                        key: ValueKey('unchecked_$date'),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.noCheckIns),
                          const SizedBox(height: 12),
                          if (future)
                            Text(l.checkInFuture)
                          else if (schedule == null)
                            Text(l.checkInNeedsSchedule)
                          else
                            FilledButton.icon(
                              key: const ValueKey('complete_checkin'),
                              onPressed: busy ? null : () => _complete(date),
                              icon: const Icon(Icons.task_alt),
                              label: Text(
                                schedule.kind == DayKind.training
                                    ? l.completeTraining
                                    : l.completeRest,
                              ),
                            ),
                        ],
                      ),
              ),
              if (controller.savingCheckIn)
                Semantics(
                  label: l.checkInSaving,
                  child: const LinearProgressIndicator(),
                ),
            ],
          ),
        ),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dateLabel(context, _selected),
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(l.dateScheduleTitle, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(scheduleLabel(l, schedule)),
              const SizedBox(height: 8),
              Text(
                overridden
                    ? l.dateOverrideLabel
                    : controller.activePlan == null
                    ? l.noActiveSchedule
                    : l.weeklySource,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              Text(l.dateOverrideHelp),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const ValueKey('edit_date_schedule'),
                    onPressed:
                        controller.savingPlan || controller.savingSchedule
                        ? null
                        : () => showDialog<void>(
                            context: context,
                            barrierDismissible: false,
                            builder: (_) => ScheduleDialog(
                              controller: controller,
                              title: dateLabel(context, _selected),
                              date: date,
                              initial: schedule,
                            ),
                          ),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(l.editDateSchedule),
                  ),
                  if (overridden)
                    TextButton(
                      key: const ValueKey('restore_schedule'),
                      onPressed:
                          controller.savingPlan || controller.savingSchedule
                          ? null
                          : () => _restore(date),
                      child: Text(l.restoreWeekly),
                    ),
                ],
              ),
            ],
          ),
        ),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.monthCheckIns, style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              if (monthly.isEmpty) Text(l.noMonthCheckIns),
              for (final item in monthly)
                ListTile(
                  key: ValueKey('history_${item.date}'),
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: item.kind == DayKind.training
                          ? MacroPalette.proteinSoft
                          : MacroPalette.restSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      item.kind == DayKind.training
                          ? Icons.task_alt
                          : Icons.spa_outlined,
                      size: 18,
                      color: item.kind == DayKind.training
                          ? MacroPalette.protein
                          : MacroPalette.rest,
                    ),
                  ),
                  title: Text(dateLabel(context, DateTime.parse(item.date))),
                  subtitle: Text(checkInLabel(l, item)),
                  onTap: () => _showHistory(item),
                ),
            ],
          ),
        ),
        Text(
          l.calendarBody,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.controller});
  final AppController controller;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final ink = readableAccent(theme.colorScheme.primary, Colors.white);
    final trainingPreview = MacroTargets(
      carbsG: controller.nutritionConfig.trainingRates.carbsPerKg,
      proteinG: controller.nutritionConfig.trainingRates.proteinPerKg,
      fatG: controller.nutritionConfig.trainingRates.fatPerKg,
    );

    return PageList(
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.languageTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              DropdownButton<LanguageMode>(
                key: const ValueKey('language_selector'),
                value: controller.languageMode,
                isExpanded: true,
                items: [
                  DropdownMenuItem(
                    value: LanguageMode.system,
                    child: Text(l.languageSystem),
                  ),
                  DropdownMenuItem(
                    value: LanguageMode.zh,
                    child: Text(l.languageChinese),
                  ),
                  DropdownMenuItem(
                    value: LanguageMode.en,
                    child: Text(l.languageEnglish),
                  ),
                ],
                onChanged: controller.savingLanguage
                    ? null
                    : (mode) async {
                        if (mode == null) return;
                        try {
                          await controller.setLanguage(mode);
                        } catch (_) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                AppLocalizations.of(context).saveFailed,
                              ),
                            ),
                          );
                        }
                      },
              ),
              const SizedBox(height: 8),
              Text(
                l.languageHelp,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(
                    alpha: 0.65,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.calculate_outlined, color: ink, size: 22),
              ),
              const SizedBox(height: 14),
              Text(l.nutritionFormulaTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                l.calculationConfigured(
                  formatMacroNumber(
                    l,
                    controller.nutritionConfig.trainingRates.carbsPerKg,
                  ),
                  formatMacroNumber(
                    l,
                    controller.nutritionConfig.trainingRates.proteinPerKg,
                  ),
                  formatMacroNumber(
                    l,
                    controller.nutritionConfig.trainingRates.fatPerKg,
                  ),
                  formatMacroNumber(
                    l,
                    controller.nutritionConfig.restRates.carbsPerKg,
                  ),
                  formatMacroNumber(
                    l,
                    controller.nutritionConfig.restRates.proteinPerKg,
                  ),
                  formatMacroNumber(
                    l,
                    controller.nutritionConfig.restRates.fatPerKg,
                  ),
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              MacroSplitBar(targets: trainingPreview),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                key: const ValueKey('settings_edit_formula'),
                onPressed: () => showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => NutritionConfigDialog(controller: controller),
                ),
                icon: const Icon(Icons.tune_rounded),
                label: Text(l.editFormula),
              ),
            ],
          ),
        ),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Color(controller.accentColor.argb),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.palette_outlined,
                      color: textOnAccent(Color(controller.accentColor.argb)),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.accentTitle, style: theme.textTheme.titleLarge),
                        Text(
                          controller.accentColor.hex,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                l.accentBody,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                key: const ValueKey('edit_accent'),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => AccentColorEditor(controller: controller),
                ),
                icon: const Icon(Icons.tune_rounded),
                label: Text(l.accentAction),
              ),
            ],
          ),
        ),
        InfoCard(
          icon: Icons.phone_android_outlined,
          title: l.localStorageTitle,
          body: l.localStorageBody,
        ),
        InfoCard(
          icon: Icons.image_outlined,
          title: l.backgroundTitle,
          body: l.backgroundLater,
        ),
      ],
    );
  }
}
