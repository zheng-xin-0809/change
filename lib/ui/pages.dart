import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../domain/models.dart';
import '../domain/nutrition_config.dart';
import '../domain/plan_templates.dart';
import '../l10n/app_localizations.dart';
import '../services/calculation_service.dart';
import 'accent_color_editor.dart';
import 'app_controller.dart';
import 'app_theme.dart';
import 'backup_dialog.dart';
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

  Future<void> _toggleTheme(BuildContext context) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final next = isDark ? ThemeMode.light : ThemeMode.dark;
    HapticFeedback.selectionClick();
    try {
      await widget.controller.setThemeMode(next);
    } catch (_) {
      if (!context.mounted) return;
      showFeedbackSnackBar(context, AppLocalizations.of(context).saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = AppSurfacePalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
    final pages = [
      HomePage(controller: widget.controller, onNavigate: _go),
      PlansPage(controller: widget.controller),
      DietPage(controller: widget.controller),
      CalendarPage(controller: widget.controller),
      SettingsPage(controller: widget.controller),
    ];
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
              const Duration(milliseconds: 220),
            ),
            child: Align(
              key: ValueKey('appbar_$_index'),
              alignment: Alignment.centerLeft,
              child: Text(titles[_index]),
            ),
          ),
          actions: [
            IconButton(
              key: const ValueKey('appbar_theme_toggle'),
              tooltip: l.toggleThemeTooltip,
              onPressed: widget.controller.savingThemeMode
                  ? null
                  : () => _toggleTheme(context),
              icon: AnimatedSwitcher(
                duration: motionDuration(
                  context,
                  const Duration(milliseconds: 180),
                ),
                child: Icon(
                  isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  key: ValueKey(isDark),
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: PreservedTabSwitcher(
                currentIndex: _index,
                children: pages,
              ),
            ),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: palette.border, width: 1)),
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
    final palette = AppSurfacePalette.of(context);
    final accent = readableAccent(
      Theme.of(context).colorScheme.primary,
      palette.card,
    );
    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: highlighted ? accent.withValues(alpha: 0.45) : palette.border,
          width: highlighted ? 1.5 : 0.9,
        ),
        boxShadow: [
          if (palette.shadow.a > 0)
            BoxShadow(
              color: palette.shadow,
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: const EdgeInsets.all(20), child: child),
      ),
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
    final palette = AppSurfacePalette.of(context);
    final ink = readableAccent(theme.colorScheme.primary, palette.card);
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: palette.accentSoft,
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

String weightRangeText(AppLocalizations l, List<WeightEntry> entries) {
  final values = entries.map((e) => e.kilograms);
  final minVal = values.reduce(math.min);
  final maxVal = values.reduce(math.max);
  final fmt = NumberFormat('0.0', l.localeName);
  return l.weightRangeLabel(fmt.format(minVal), fmt.format(maxVal));
}

String formatSignedDelta(double delta) {
  final rounded = (delta * 10).round() / 10;
  final sign = rounded > 0 ? '+' : '';
  return '$sign${rounded.toStringAsFixed(1)}';
}

bool _isSameSchedule(DaySchedule? a, DaySchedule? b) {
  if (a == null || b == null) return a == b;
  if (a.kind != b.kind || a.time != b.time) return false;
  if (a.bodyParts.length != b.bodyParts.length) return false;
  for (var i = 0; i < a.bodyParts.length; i++) {
    if (a.bodyParts[i] != b.bodyParts[i]) return false;
  }
  return true;
}

IconData mealIcon(MealType meal) => switch (meal) {
  MealType.breakfast => Icons.wb_sunny_outlined,
  MealType.preWorkout => Icons.bolt_outlined,
  MealType.postWorkout => Icons.local_fire_department_outlined,
  MealType.other => Icons.restaurant_outlined,
};

Color mealAccentColor(AppSurfacePalette palette, MealType meal) =>
    switch (meal) {
      MealType.breakfast => palette.carbs,
      MealType.preWorkout => palette.fat,
      MealType.postWorkout => palette.protein,
      MealType.other => palette.otherMeal,
    };

Widget _weightDeltaPill(
  BuildContext context,
  AppLocalizations l,
  double delta,
) {
  final palette = AppSurfacePalette.of(context);
  final rounded = (delta * 10).round() / 10;
  if (rounded == 0) {
    return StatPill(
      icon: Icons.horizontal_rule_rounded,
      label: l.weightUnchanged,
      backgroundColor: palette.cardSubtle,
      foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }
  final isDown = rounded < 0;
  return StatPill(
    icon: isDown ? Icons.trending_down_rounded : Icons.trending_up_rounded,
    label: l.weightDeltaChange(formatSignedDelta(rounded)),
    backgroundColor: isDown ? palette.proteinSoft : palette.carbsSoft,
    foregroundColor: isDown ? palette.proteinOnSoft : palette.carbsOnSoft,
  );
}

String _calorieStatusLabel(
  AppLocalizations l,
  MacroTargets logged,
  MacroTargets target,
) {
  if (target.calories <= 0) return '';
  final fmt = NumberFormat('0', l.localeName);
  if (logged.calories > target.calories * 1.05) {
    return l.overTargetKcal(
      fmt.format((logged.calories - target.calories).round()),
    );
  }
  if (logged.calories >= target.calories * 0.95) {
    return l.targetReached;
  }
  return l.remainingKcal(
    fmt.format(
      (target.calories - logged.calories).clamp(0, double.infinity).round(),
    ),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.controller,
    required this.onNavigate,
  });
  final AppController controller;
  final ValueChanged<int> onNavigate;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    final today = localDateKey(widget.controller.now());
    if (!widget.controller.hasMealsLoaded(today)) {
      unawaited(widget.controller.ensureMealsLoaded(today));
    }
  }

  Future<void> _completeToday(BuildContext context, String today) async {
    try {
      await widget.controller.completeDate(today);
      HapticFeedback.mediumImpact();
      if (!context.mounted) return;
      showFeedbackSnackBar(context, AppLocalizations.of(context).checkInSaved);
    } catch (_) {
      if (!context.mounted) return;
      showFeedbackSnackBar(context, AppLocalizations.of(context).checkInFailed);
    }
  }

  Future<void> _quickSwitchScenario(
    BuildContext context, {
    required DateTime now,
    required String today,
    required DaySchedule? current,
    required AllocationScenario scenario,
  }) async {
    final controller = widget.controller;
    final weekly = controller.weeklySchedule(now.weekday);
    HapticFeedback.selectionClick();

    if (scenario == AllocationScenario.rest) {
      if (current?.kind == DayKind.rest) return;
      const next = DaySchedule(kind: DayKind.rest);
      try {
        if (controller.hasOverride(today) && _isSameSchedule(weekly, next)) {
          await controller.restoreDateSchedule(today);
          if (!context.mounted) return;
          showFeedbackSnackBar(
            context,
            AppLocalizations.of(context).scheduleRestored,
          );
        } else {
          await controller.saveDateSchedule(today, next);
          if (!context.mounted) return;
          showFeedbackSnackBar(
            context,
            AppLocalizations.of(context).scheduleSaved,
          );
        }
      } catch (_) {
        if (!context.mounted) return;
        showFeedbackSnackBar(context, AppLocalizations.of(context).saveFailed);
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

    final reusableParts =
        (current != null &&
            current.kind == DayKind.training &&
            current.bodyParts.isNotEmpty)
        ? current.bodyParts
        : (weekly != null &&
              weekly.kind == DayKind.training &&
              weekly.bodyParts.isNotEmpty)
        ? weekly.bodyParts
        : const <BodyPart>[];

    if (reusableParts.isNotEmpty) {
      final next = DaySchedule(
        kind: DayKind.training,
        time: targetTime,
        bodyParts: reusableParts,
        exerciseIds: current?.kind == DayKind.training
            ? current!.exerciseIds
            : (weekly?.exerciseIds ?? const []),
      );
      if (_isSameSchedule(current, next)) return;
      try {
        if (controller.hasOverride(today) && _isSameSchedule(weekly, next)) {
          await controller.restoreDateSchedule(today);
          if (!context.mounted) return;
          showFeedbackSnackBar(
            context,
            AppLocalizations.of(context).scheduleRestored,
          );
        } else {
          await controller.saveDateSchedule(today, next);
          if (!context.mounted) return;
          showFeedbackSnackBar(
            context,
            AppLocalizations.of(context).scheduleSaved,
          );
        }
      } catch (_) {
        if (!context.mounted) return;
        showFeedbackSnackBar(context, AppLocalizations.of(context).saveFailed);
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
      await widget.controller.restoreDateSchedule(today);
      HapticFeedback.lightImpact();
      if (!context.mounted) return;
      showFeedbackSnackBar(
        context,
        AppLocalizations.of(context).scheduleRestored,
      );
    } catch (_) {
      if (!context.mounted) return;
      showFeedbackSnackBar(context, AppLocalizations.of(context).saveFailed);
    }
  }

  Future<void> _quickRecordWeight(BuildContext context, String today) async {
    try {
      final existing = await widget.controller.records.weightFor(today);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => WeightDialog(
          controller: widget.controller,
          date: today,
          existing: existing,
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      showFeedbackSnackBar(context, AppLocalizations.of(context).loadFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = AppSurfacePalette.of(context);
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
    final ink = readableAccent(primary, palette.card);
    final canRestoreWeekly =
        controller.hasOverride(today) && controller.activePlan != null;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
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
                        backgroundColor: palette.carbsSoft,
                        foregroundColor: palette.carbsOnSoft,
                      ),
                    if (monthCounts.training > 0)
                      StatPill(
                        icon: Icons.fitness_center_rounded,
                        label: l.monthTrainingCount(monthCounts.training),
                        backgroundColor: palette.proteinSoft,
                        foregroundColor: palette.proteinOnSoft,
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
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: heroFg.withValues(alpha: 0.88),
                    ),
                  ),
                  if (controller.activePlan case final plan?)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: heroFg.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        plan.name,
                        key: const ValueKey('home_active_plan'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: heroFg,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (controller.hasOverride(today))
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: heroFg.withValues(alpha: 0.2),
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
              const SizedBox(height: 10),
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
                    style: theme.textTheme.titleLarge?.copyWith(color: heroFg),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Divider(
                height: 1,
                thickness: 1,
                color: heroFg.withValues(alpha: 0.14),
              ),
              const SizedBox(height: 12),
              Text(
                l.quickSwitchSlot,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: heroFg.withValues(alpha: 0.84),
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
                SpringPop(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: heroFg.withValues(alpha: 0.16),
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
                ),
              ],
              const SizedBox(height: 14),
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
                  if (canRestoreWeekly)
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
                _NutritionRingHeader(
                  logged: todayLogged,
                  target: targets.daily,
                  largeText: largeText,
                  ringSize: 96,
                  showMacroSummary: true,
                ),
                const SizedBox(height: 14),
                MacroSplitBar(targets: targets.daily),
                const SizedBox(height: 14),
                AnimatedMacroBar(
                  label: l.carbs,
                  valueText: l.loggedVsTarget(
                    formatMacroNumber(l, todayLogged.carbsG),
                    formatMacroNumber(l, targets.daily.carbsG),
                  ),
                  logged: todayLogged.carbsG,
                  target: targets.daily.carbsG,
                  color: palette.carbs,
                  trackColor: palette.carbsSoft,
                ),
                AnimatedMacroBar(
                  label: l.protein,
                  valueText: l.loggedVsTarget(
                    formatMacroNumber(l, todayLogged.proteinG),
                    formatMacroNumber(l, targets.daily.proteinG),
                  ),
                  logged: todayLogged.proteinG,
                  target: targets.daily.proteinG,
                  color: palette.protein,
                  trackColor: palette.proteinSoft,
                ),
                AnimatedMacroBar(
                  label: l.fat,
                  valueText: l.loggedVsTarget(
                    formatMacroNumber(l, todayLogged.fatG),
                    formatMacroNumber(l, targets.daily.fatG),
                  ),
                  logged: todayLogged.fatG,
                  target: targets.daily.fatG,
                  color: palette.fat,
                  trackColor: palette.fatSoft,
                ),
                const SizedBox(height: 4),
                for (final meal in MealType.values)
                  _HomeMealPreviewRow(
                    key: ValueKey('home_meal_${meal.id}'),
                    meal: meal,
                    target: targets.meals[meal]!,
                    logged: controller.mealTotalsForType(today, meal),
                    hasEntries: controller
                        .mealsForDateAndType(today, meal)
                        .isNotEmpty,
                    onTap: () => showDialog<void>(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => MealDialog(
                        controller: controller,
                        date: today,
                        type: meal,
                        target: targets.meals[meal],
                        alreadyLogged: controller.mealTotalsForType(
                          today,
                          meal,
                        ),
                      ),
                    ),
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
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (weight == null)
                      FilledButton.tonalIcon(
                        key: const ValueKey('home_setup_weight'),
                        onPressed: () => _quickRecordWeight(context, today),
                        icon: const Icon(Icons.monitor_weight_outlined),
                        label: Text(l.quickSetupWeight),
                      ),
                    if (todaySchedule == null)
                      FilledButton.tonalIcon(
                        key: const ValueKey('home_setup_schedule'),
                        onPressed: busy
                            ? null
                            : () => showDialog<void>(
                                context: context,
                                barrierDismissible: false,
                                builder: (_) => ScheduleDialog(
                                  controller: controller,
                                  title: dateLabel(context, now),
                                  date: today,
                                ),
                              ),
                        icon: const Icon(Icons.event_note_outlined),
                        label: Text(l.quickSetupSchedule),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const ValueKey('home_open_diet_meals'),
                    onPressed: () => widget.onNavigate(2),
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
                    backgroundColor: palette.accentSoft,
                    foregroundColor: ink,
                  ),
                  if (weightDelta != null)
                    _weightDeltaPill(context, l, weightDelta),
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
                        if (weight == null)
                          Text(l.noWeight, style: theme.textTheme.headlineSmall)
                        else
                          AnimatedMetricText(
                            value: weight.kilograms,
                            format: (v) => weightLabel(context, v),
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
                WeightTrendSparkline(
                  entries: controller.weightHistory,
                  rangeLabel: weightRangeText(l, controller.weightHistory),
                  averageLabel: controller.averageRecentWeight == null
                      ? null
                      : l.weightAvgLabel(
                          formatMacroNumber(l, controller.averageRecentWeight!),
                        ),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const ValueKey('home_weight'),
                    onPressed: () => widget.onNavigate(2),
                    icon: const Icon(Icons.add),
                    label: Text(l.openDiet),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => widget.onNavigate(1),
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

class _NutritionRingHeader extends StatelessWidget {
  const _NutritionRingHeader({
    required this.logged,
    required this.target,
    required this.largeText,
    required this.ringSize,
    required this.showMacroSummary,
  });

  final MacroTargets logged;
  final MacroTargets target;
  final bool largeText;
  final double ringSize;
  final bool showMacroSummary;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = AppSurfacePalette.of(context);
    final ink = readableAccent(theme.colorScheme.primary, palette.card);
    final fmt = NumberFormat('0', l.localeName);
    final status = _calorieStatusLabel(l, logged, target);
    final isOver =
        target.calories > 0 && logged.calories > target.calories * 1.05;

    final ring = CalorieRingGauge(
      loggedCalories: logged.calories,
      targetCalories: target.calories,
      centerTitle: fmt.format(logged.calories.round()),
      centerSubtitle: l.kcalUnit,
      animatedNumberValue: logged.calories,
      animatedNumberFormat: (v) => fmt.format(v.round()),
      semanticsLabel:
          '${fmt.format(logged.calories.round())} / ${fmt.format(target.calories.round())} ${l.kcalUnit}',
      size: ringSize,
    );

    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedMetricText(
          value: target.calories,
          format: (v) => l.dailyTargetSummary(fmt.format(v.round())),
          style: theme.textTheme.headlineSmall,
        ),
        if (showMacroSummary) ...[
          const SizedBox(height: 4),
          Text(
            macrosSummaryLabel(l, target),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (status.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            status,
            style: theme.textTheme.labelLarge?.copyWith(
              color: isOver ? palette.carbs : ink,
            ),
          ),
        ],
      ],
    );

    if (largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [ring, const SizedBox(height: 12), details],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ring,
        const SizedBox(width: 16),
        Expanded(child: details),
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
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: TactilePress(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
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
    super.key,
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
    final palette = AppSurfacePalette.of(context);
    final accent = mealAccentColor(palette, meal);
    final done =
        hasEntries &&
        !target.isZero &&
        logged.calories >= target.calories * 0.95;
    final ratio = target.calories <= 0
        ? (hasEntries ? 1.0 : 0.0)
        : (logged.calories / target.calories).clamp(0.0, 1.0);
    final duration = motionDuration(context, const Duration(milliseconds: 280));

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        label: '${mealLabel(l, meal)}, ${macrosSummaryLabel(l, target)}',
        child: TactilePress(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            decoration: BoxDecoration(
              color: palette.cardSubtle,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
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
                          Text(
                            mealLabel(l, meal),
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            macrosSummaryLabel(l, target),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      done
                          ? Icons.check_circle_rounded
                          : Icons.add_circle_outline_rounded,
                      size: 20,
                      color: done
                          ? palette.protein
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
                if (!target.isZero || hasEntries) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      height: 3,
                      color: palette.border,
                      alignment: Alignment.centerLeft,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: ratio),
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        builder: (context, animated, _) => FractionallySizedBox(
                          widthFactor: animated,
                          child: Container(
                            color: done ? palette.protein : accent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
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
      showFeedbackSnackBar(
        context,
        AppLocalizations.of(context).planActivated(plan.name),
      );
    } catch (_) {
      if (!context.mounted) return;
      showFeedbackSnackBar(
        context,
        AppLocalizations.of(context).planChangeFailed,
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

  Future<void> _applyTemplate(BuildContext context, PlanTemplateId id) async {
    try {
      await controller.applyWeeklyTemplate(buildWeeklyTemplate(id));
      HapticFeedback.mediumImpact();
      if (!context.mounted) return;
      showFeedbackSnackBar(
        context,
        AppLocalizations.of(context).templateApplied,
      );
    } catch (_) {
      if (!context.mounted) return;
      showFeedbackSnackBar(context, AppLocalizations.of(context).saveFailed);
    }
  }

  String _templateLabel(AppLocalizations l, PlanTemplateId id) => switch (id) {
    PlanTemplateId.ppl => l.templatePpl,
    PlanTemplateId.upperLower => l.templateUpperLower,
    PlanTemplateId.threeDay => l.templateThreeDay,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = AppSurfacePalette.of(context);
    final ink = readableAccent(theme.colorScheme.primary, palette.card);
    final todayWeekday = controller.now().weekday;
    final busy = controller.savingPlan || controller.savingSchedule;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 17.5;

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
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          plan.name,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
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
                const SizedBox(height: 8),
                if (plan.active)
                  StatPill(
                    icon: Icons.check_circle_outline_rounded,
                    label: l.currentPlan,
                    backgroundColor: palette.accentSoft,
                    foregroundColor: ink,
                  )
                else
                  OutlinedButton(
                    key: ValueKey('activate_${plan.id}'),
                    onPressed: busy ? null : () => _activate(context, plan),
                    child: Text(l.usePlan),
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
                Text(
                  l.templateQuickApplyTitle,
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final template in weeklyPlanTemplates)
                      ActionChip(
                        key: ValueKey('template_${template.id.name}'),
                        avatar: const Icon(
                          Icons.auto_awesome_outlined,
                          size: 16,
                        ),
                        label: Text(_templateLabel(l, template.id)),
                        onPressed: busy
                            ? null
                            : () => _applyTemplate(context, template.id),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(l.weeklyOverviewTitle, style: theme.textTheme.labelLarge),
                const SizedBox(height: 8),
                if (largeText)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var weekday = 1; weekday <= 7; weekday++)
                        SizedBox(
                          width: 48,
                          child: _WeekdayMiniPill(
                            key: ValueKey('week_pill_$weekday'),
                            weekdayName: weekdayLabel(l, weekday),
                            label: calendarWeekdayLabel(l, weekday),
                            schedule: controller.weeklySchedule(weekday),
                            isToday: weekday == todayWeekday,
                            onTap: busy
                                ? null
                                : () => _editWeekday(context, weekday),
                          ),
                        ),
                    ],
                  )
                else
                  Row(
                    children: [
                      for (var weekday = 1; weekday <= 7; weekday++) ...[
                        Expanded(
                          child: _WeekdayMiniPill(
                            key: ValueKey('week_pill_$weekday'),
                            weekdayName: weekdayLabel(l, weekday),
                            label: calendarWeekdayLabel(l, weekday),
                            schedule: controller.weeklySchedule(weekday),
                            isToday: weekday == todayWeekday,
                            onTap: busy
                                ? null
                                : () => _editWeekday(context, weekday),
                          ),
                        ),
                        if (weekday < 7) const SizedBox(width: 5),
                      ],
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
    required this.weekdayName,
    required this.label,
    required this.schedule,
    required this.isToday,
    required this.onTap,
  });

  final String weekdayName;
  final String label;
  final DaySchedule? schedule;
  final bool isToday;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = AppSurfacePalette.of(context);
    final isTraining = schedule?.kind == DayKind.training;
    final isRest = schedule?.kind == DayKind.rest;
    final bg = isTraining
        ? theme.colorScheme.primary
        : isRest
        ? palette.restSoft
        : palette.cardSubtle;
    final fg = isTraining
        ? textOnAccent(theme.colorScheme.primary)
        : isRest
        ? palette.restOnSoft
        : theme.colorScheme.onSurfaceVariant;

    return Semantics(
      button: true,
      label: '$weekdayName, ${scheduleLabel(l, schedule)}',
      child: TactilePress(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: motionDuration(context, const Duration(milliseconds: 180)),
          height: 50,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isToday
                  ? readableAccent(theme.colorScheme.primary, palette.card)
                  : palette.border,
              width: isToday ? 2 : 1,
            ),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isTraining ? fg : Colors.transparent,
                  border: isRest
                      ? Border.all(color: fg, width: 1.4)
                      : !isTraining
                      ? Border.all(color: fg.withValues(alpha: 0.35), width: 1)
                      : null,
                ),
              ),
            ],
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
    final palette = AppSurfacePalette.of(context);
    final isTraining = schedule?.kind == DayKind.training;
    final isRest = schedule?.kind == DayKind.rest;
    final ink = readableAccent(theme.colorScheme.primary, palette.card);
    final iconColor = isTraining
        ? ink
        : isRest
        ? palette.restOnSoft
        : theme.colorScheme.onSurfaceVariant;

    return ListTile(
      key: ValueKey('weekday_$weekday'),
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: isTraining
              ? palette.accentSoft
              : isRest
              ? palette.restSoft
              : palette.cardSubtle,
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
            ? theme.textTheme.titleMedium?.copyWith(color: ink)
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
  int _loadSeq = 0;

  @override
  void initState() {
    super.initState();
    final now = widget.controller.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    unawaited(_ensureDateAndPreviousLoaded(_selectedDate));
  }

  Future<void> _ensureDateAndPreviousLoaded(DateTime target) async {
    final seq = ++_loadSeq;
    final dateKey = localDateKey(target);
    final prevKey = localDateKey(
      DateTime(target.year, target.month, target.day - 1),
    );
    try {
      await widget.controller.ensureMealsLoaded(dateKey);
      await widget.controller.ensureMealsLoaded(prevKey);
    } catch (_) {
      if (!mounted || seq != _loadSeq) return;
      showFeedbackSnackBar(context, AppLocalizations.of(context).loadFailed);
    }
  }

  Future<void> _selectDate(DateTime next) async {
    HapticFeedback.selectionClick();
    final normalized = DateTime(next.year, next.month, next.day);
    setState(() => _selectedDate = normalized);
    final seq = ++_loadSeq;
    final dateKey = localDateKey(normalized);
    final prevKey = localDateKey(
      DateTime(normalized.year, normalized.month, normalized.day - 1),
    );
    try {
      await widget.controller.loadMealsForDate(dateKey);
      await widget.controller.ensureMealsLoaded(prevKey);
    } catch (_) {
      if (!mounted || seq != _loadSeq) return;
      showFeedbackSnackBar(context, AppLocalizations.of(context).loadFailed);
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
      showFeedbackSnackBar(context, AppLocalizations.of(context).loadFailed);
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
      showFeedbackSnackBar(context, l.mealSaved);
    } catch (_) {
      if (!mounted) return;
      showFeedbackSnackBar(context, l.saveFailed);
    }
  }

  Future<void> _copyYesterday(String fromDate, String toDate) async {
    final l = AppLocalizations.of(context);
    try {
      final copied = await widget.controller.copyMealsFromDate(
        fromDate,
        toDate,
      );
      if (copied.isEmpty) return;
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      final ids = copied.map((e) => e.id).toList();
      showFeedbackSnackBar(
        context,
        l.mealsCopied,
        action: SnackBarAction(
          label: l.undo,
          onPressed: () {
            unawaited(widget.controller.deleteMealsBatch(toDate, ids));
          },
        ),
      );
    } catch (_) {
      if (!mounted) return;
      showFeedbackSnackBar(context, l.saveFailed);
    }
  }

  Future<void> _deleteMeal(MealEntry entry) async {
    final l = AppLocalizations.of(context);
    try {
      await widget.controller.deleteMeal(entry.date, entry.id);
      HapticFeedback.lightImpact();
      if (!mounted) return;
      showFeedbackSnackBar(
        context,
        l.mealDeleted,
        action: SnackBarAction(
          label: l.undo,
          onPressed: () {
            unawaited(widget.controller.saveMeal(entry));
          },
        ),
      );
    } catch (_) {
      if (!mounted) return;
      showFeedbackSnackBar(context, l.saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = AppSurfacePalette.of(context);
    final controller = widget.controller;
    final now = controller.now();
    final todayKey = localDateKey(now);
    final date = localDateKey(_selectedDate);
    final prevDate = localDateKey(
      DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day - 1),
    );
    final isToday = date == todayKey;
    final weight = controller.latest;
    final weightDelta = controller.latestWeightDelta;
    final schedule = controller.scheduleForDate(date);
    final targets = controller.nutritionTargetsForDate(date);
    final dailyLogged = controller.mealTotalsForDate(date);
    final currentMeals = controller.mealsForDate(date);
    final yesterdayMeals = controller.mealsForDate(prevDate);
    final yesterdayTotals = controller.mealTotalsForDate(prevDate);
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;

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
                    _weightDeltaPill(context, l, weightDelta),
                ],
              ),
              const SizedBox(height: 10),
              if (weight == null)
                Text(l.noWeight, style: theme.textTheme.headlineSmall)
              else
                AnimatedMetricText(
                  value: weight.kilograms,
                  format: (v) => weightLabel(context, v),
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
                WeightTrendSparkline(
                  entries: controller.weightHistory,
                  rangeLabel: weightRangeText(l, controller.weightHistory),
                  averageLabel: controller.averageRecentWeight == null
                      ? null
                      : l.weightAvgLabel(
                          formatMacroNumber(l, controller.averageRecentWeight!),
                        ),
                ),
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
                      DateTime(
                        _selectedDate.year,
                        _selectedDate.month,
                        _selectedDate.day - 1,
                      ),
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
                    onPressed: () => _selectDate(
                      DateTime(
                        _selectedDate.year,
                        _selectedDate.month,
                        _selectedDate.day + 1,
                      ),
                    ),
                    icon: const Icon(Icons.chevron_right),
                    label: Text(l.nextDay),
                  ),
                ],
              ),
              if (currentMeals.isEmpty && yesterdayMeals.isNotEmpty) ...[
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  key: const ValueKey('copy_yesterday_meals'),
                  onPressed: controller.savingMeal
                      ? null
                      : () => _copyYesterday(prevDate, date),
                  icon: const Icon(Icons.content_copy_rounded),
                  label: Text(
                    l.copyYesterdayMeals(
                      yesterdayMeals.length,
                      NumberFormat(
                        '0',
                        l.localeName,
                      ).format(yesterdayTotals.calories.round()),
                    ),
                  ),
                ),
              ],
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
                _NutritionRingHeader(
                  logged: dailyLogged,
                  target: targets.daily,
                  largeText: largeText,
                  ringSize: 100,
                  showMacroSummary: false,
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
                  color: palette.carbs,
                  trackColor: palette.carbsSoft,
                ),
                AnimatedMacroBar(
                  label: l.protein,
                  valueText: l.loggedVsTarget(
                    formatMacroNumber(l, dailyLogged.proteinG),
                    formatMacroNumber(l, targets.daily.proteinG),
                  ),
                  logged: dailyLogged.proteinG,
                  target: targets.daily.proteinG,
                  color: palette.protein,
                  trackColor: palette.proteinSoft,
                ),
                AnimatedMacroBar(
                  label: l.fat,
                  valueText: l.loggedVsTarget(
                    formatMacroNumber(l, dailyLogged.fatG),
                    formatMacroNumber(l, targets.daily.fatG),
                  ),
                  logged: dailyLogged.fatG,
                  target: targets.daily.fatG,
                  color: palette.fat,
                  trackColor: palette.fatSoft,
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
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.dailyMeals, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              l.swipeToDeleteHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        for (final meal in MealType.values)
          _MealSectionCard(
            meal: meal,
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
                alreadyLogged: controller.mealTotalsForType(date, meal),
              ),
            ),
            onEdit: (entry) {
              final others = controller
                  .mealsForDateAndType(date, meal)
                  .where((item) => item.id != entry.id)
                  .fold(
                    MacroTargets.zero,
                    (total, item) =>
                        total +
                        MacroTargets(
                          carbsG: item.carbsG,
                          proteinG: item.proteinG,
                          fatG: item.fatG,
                        ),
                  );
              showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (_) => MealDialog(
                  controller: controller,
                  date: date,
                  type: meal,
                  existing: entry,
                  target: targets?.meals[meal],
                  alreadyLogged: others,
                ),
              );
            },
            onDelete: _deleteMeal,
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
    final palette = AppSurfacePalette.of(context);
    final accent = mealAccentColor(palette, meal);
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
                  SpringPop(
                    child: StatPill(
                      icon: Icons.check_circle_rounded,
                      label: l.targetReached,
                      backgroundColor: palette.proteinSoft,
                      foregroundColor: palette.proteinOnSoft,
                    ),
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
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Dismissible(
                      key: ValueKey('dismiss_${entry.id}'),
                      direction: busy
                          ? DismissDirection.none
                          : DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 18),
                        color: theme.colorScheme.errorContainer,
                        child: Icon(
                          Icons.delete_outline,
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                      onDismissed: (_) => onDelete(entry),
                      child: Material(
                        color: palette.cardSubtle,
                        child: ListTile(
                          key: ValueKey('meal_entry_${entry.id}'),
                          contentPadding: const EdgeInsets.fromLTRB(
                            12,
                            2,
                            4,
                            2,
                          ),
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
  int _weeklySelectedIndex = 6;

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final detail = _detailKey.currentContext;
      if (detail != null) {
        Scrollable.ensureVisible(
          detail,
          duration: motionDuration(context, const Duration(milliseconds: 260)),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _complete(String date) async {
    try {
      await widget.controller.completeDate(date);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      showFeedbackSnackBar(context, AppLocalizations.of(context).checkInSaved);
    } catch (_) {
      if (!mounted) return;
      showFeedbackSnackBar(context, AppLocalizations.of(context).checkInFailed);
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
      showFeedbackSnackBar(
        context,
        AppLocalizations.of(context).checkInRemoved,
      );
    } catch (_) {
      if (!mounted) return;
      showFeedbackSnackBar(context, AppLocalizations.of(context).checkInFailed);
    }
  }

  Future<void> _restore(String date) async {
    try {
      await widget.controller.restoreDateSchedule(date);
      HapticFeedback.lightImpact();
      if (!mounted) return;
      showFeedbackSnackBar(
        context,
        AppLocalizations.of(context).scheduleRestored,
      );
    } catch (_) {
      if (!mounted) return;
      showFeedbackSnackBar(context, AppLocalizations.of(context).saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = AppSurfacePalette.of(context);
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
    final markerColor = readableAccent(theme.colorScheme.primary, palette.card);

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
                    backgroundColor: palette.proteinSoft,
                    foregroundColor: palette.proteinOnSoft,
                  ),
                  StatPill(
                    key: const ValueKey('calendar_month_rest'),
                    icon: Icons.spa_outlined,
                    label: l.monthRestCount(monthCounts.rest),
                    backgroundColor: palette.restSoft,
                    foregroundColor: palette.restOnSoft,
                  ),
                  if (streak > 0)
                    StatPill(
                      icon: Icons.local_fire_department_rounded,
                      label: l.streakDays(streak),
                      backgroundColor: palette.carbsSoft,
                      foregroundColor: palette.carbsOnSoft,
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
                    color: palette.accentSoft,
                    shape: BoxShape.circle,
                  ),
                  todayTextStyle: TextStyle(
                    color: markerColor,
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
                        : markerColor;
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
              const SizedBox(height: 10),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _CalendarLegendItem(
                    color: markerColor,
                    filled: true,
                    label: l.calendarTrainingLegend
                        .replaceFirst('● ', '')
                        .trim(),
                  ),
                  _CalendarLegendItem(
                    color: markerColor,
                    filled: false,
                    label: l.calendarRestLegend.replaceFirst('○ ', '').trim(),
                  ),
                ],
              ),
            ],
          ),
        ),
        _WeeklyInsightsCard(
          controller: controller,
          selectedIndex: _weeklySelectedIndex,
          onSelect: (index) => setState(() => _weeklySelectedIndex = index),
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
              Text(l.dateScheduleTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 10),
              Text(scheduleLabel(l, schedule)),
              const SizedBox(height: 6),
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
              const SizedBox(height: 14),
              Text(l.dateOverrideHelp),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const ValueKey('edit_date_schedule'),
                    onPressed: busy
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
                      onPressed: busy ? null : () => _restore(date),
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
                TactilePress(
                  onTap: () => _showHistory(item),
                  borderRadius: BorderRadius.circular(12),
                  child: ListTile(
                    key: ValueKey('history_${item.date}'),
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: item.kind == DayKind.training
                            ? palette.proteinSoft
                            : palette.restSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        item.kind == DayKind.training
                            ? Icons.task_alt
                            : Icons.spa_outlined,
                        size: 18,
                        color: item.kind == DayKind.training
                            ? palette.proteinOnSoft
                            : palette.restOnSoft,
                      ),
                    ),
                    title: Text(dateLabel(context, DateTime.parse(item.date))),
                    subtitle: Text(checkInLabel(l, item)),
                  ),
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

class _CalendarLegendItem extends StatelessWidget {
  const _CalendarLegendItem({
    required this.color,
    required this.filled,
    required this.label,
  });

  final Color color;
  final bool filled;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled ? color : Colors.transparent,
          border: Border.all(color: color, width: 1.6),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.bodyMedium),
    ],
  );
}

class _WeeklyInsightsCard extends StatelessWidget {
  const _WeeklyInsightsCard({
    required this.controller,
    required this.selectedIndex,
    required this.onSelect,
  });

  final AppController controller;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = AppSurfacePalette.of(context);
    final points = controller.weeklyNutritionPoints(controller.now());
    final safeIndex = selectedIndex.clamp(0, points.length - 1);
    final selectedPoint = points[safeIndex];
    final loggedDays = points.where((p) => !p.logged.isZero).toList();
    final avgKcal = loggedDays.isEmpty
        ? 0.0
        : loggedDays.fold<double>(0, (sum, p) => sum + p.logged.calories) /
              loggedDays.length;
    final fmt = NumberFormat('0', l.localeName);

    final bars = [
      for (final point in points)
        WeeklyBarDatum(
          date: point.date,
          shortLabel: calendarWeekdayLabel(
            l,
            DateTime.parse(point.date).weekday,
          ),
          loggedCalories: point.logged.calories,
          targetCalories: point.target?.calories ?? 0,
          isTraining: point.schedule?.kind == DayKind.training,
          checkedIn: point.checkIn != null,
        ),
    ];

    return SectionCard(
      key: const ValueKey('weekly_insights_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.weeklyInsightsTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StatPill(
                icon: Icons.bar_chart_rounded,
                label: l.weeklyAvgKcal(fmt.format(avgKcal.round())),
                backgroundColor: palette.accentSoft,
                foregroundColor: readableAccent(
                  theme.colorScheme.primary,
                  palette.accentSoft,
                ),
              ),
              StatPill(
                icon: Icons.check_circle_outline_rounded,
                label: l.weeklyDaysOnTarget(loggedDays.length, points.length),
                backgroundColor: palette.proteinSoft,
                foregroundColor: palette.proteinOnSoft,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (loggedDays.isEmpty)
            Text(
              l.weeklyNoData,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else ...[
            WeeklyCaloriesChart(
              data: bars,
              selectedIndex: safeIndex,
              onSelect: onSelect,
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: motionDuration(
                context,
                const Duration(milliseconds: 180),
              ),
              child: Container(
                key: ValueKey('weekly_detail_${selectedPoint.date}'),
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.cardSubtle,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dateLabel(context, DateTime.parse(selectedPoint.date)),
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      selectedPoint.logged.isZero
                          ? l.noMealEntries
                          : '${caloriesSummaryLabel(l, selectedPoint.logged)} · ${macrosSummaryLabel(l, selectedPoint.logged)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (selectedPoint.checkIn case final ci?) ...[
                      const SizedBox(height: 4),
                      Text(
                        checkInLabel(l, ci),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: palette.proteinOnSoft,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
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
    final palette = AppSurfacePalette.of(context);
    final ink = readableAccent(theme.colorScheme.primary, palette.card);
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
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
              Text(l.themeTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              if (largeText)
                DropdownButton<ThemeMode>(
                  key: const ValueKey('theme_mode_selector'),
                  value: controller.themeMode,
                  isExpanded: true,
                  items: [
                    DropdownMenuItem(
                      value: ThemeMode.system,
                      child: Text(l.themeSystem),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.light,
                      child: Text(l.themeLight),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.dark,
                      child: Text(l.themeDark),
                    ),
                  ],
                  onChanged: controller.savingThemeMode
                      ? null
                      : (mode) async {
                          if (mode == null) return;
                          try {
                            await controller.setThemeMode(mode);
                          } catch (_) {
                            if (!context.mounted) return;
                            showFeedbackSnackBar(
                              context,
                              AppLocalizations.of(context).saveFailed,
                            );
                          }
                        },
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    key: const ValueKey('theme_mode_selector'),
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text(
                          l.themeSystem,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text(
                          l.themeLight,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text(
                          l.themeDark,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    selected: {controller.themeMode},
                    onSelectionChanged: controller.savingThemeMode
                        ? null
                        : (selection) async {
                            HapticFeedback.selectionClick();
                            try {
                              await controller.setThemeMode(selection.first);
                            } catch (_) {
                              if (!context.mounted) return;
                              showFeedbackSnackBar(
                                context,
                                AppLocalizations.of(context).saveFailed,
                              );
                            }
                          },
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                l.themeHelp,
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
              Text(l.languageTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              InputDecorator(
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<LanguageMode>(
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
                              showFeedbackSnackBar(
                                context,
                                AppLocalizations.of(context).saveFailed,
                              );
                            }
                          },
                  ),
                ),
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
                  color: palette.accentSoft,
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
                  barrierDismissible: false,
                  builder: (_) => AccentColorEditor(controller: controller),
                ),
                icon: const Icon(Icons.tune_rounded),
                label: Text(l.accentAction),
              ),
            ],
          ),
        ),
        SectionCard(
          key: const ValueKey('settings_backup_card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.accentSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.backup_outlined, color: ink, size: 22),
              ),
              const SizedBox(height: 14),
              Text(l.backupTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                l.backupSubtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.tonalIcon(
                key: const ValueKey('open_backup_dialog'),
                onPressed: () => showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => BackupDialog(controller: controller),
                ),
                icon: const Icon(Icons.import_export_rounded),
                label: Text(l.backupAction),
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
