import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../domain/models.dart';
import '../l10n/app_localizations.dart';
import 'app_controller.dart';
import 'app_theme.dart';
import 'labels.dart';
import 'weight_dialog.dart';
import 'accent_color_editor.dart';
import 'plan_dialog.dart';
import 'schedule_dialog.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller});
  final AppController controller;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  void _go(int value) => setState(() => _index = value);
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
      Icons.fitness_center,
      Icons.restaurant_outlined,
      Icons.calendar_month_outlined,
      Icons.settings_outlined,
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
        appBar: AppBar(title: Text(titles[_index])),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: content,
            ),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _go,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          height: 84,
          destinations: List.generate(
            labels.length,
            (i) => NavigationDestination(
              key: ValueKey('nav_$i'),
              icon: Icon(icons[i]),
              label: labels[i],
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
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
    children: [
      for (final child in children)
        Padding(padding: const EdgeInsets.only(bottom: 16), child: child),
    ],
  );
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    child: Padding(padding: const EdgeInsets.all(20), child: child),
  );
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
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 16),
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(body, style: Theme.of(context).textTheme.bodyLarge),
      ],
    ),
  );
}

String dateLabel(BuildContext context, DateTime date) =>
    DateFormat.yMMMd(AppLocalizations.of(context).localeName).format(date);
String weightLabel(BuildContext context, double value) {
  final l = AppLocalizations.of(context);
  return l.weightValue(NumberFormat('0.##', l.localeName).format(value));
}

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.controller,
    required this.onNavigate,
  });
  final AppController controller;
  final ValueChanged<int> onNavigate;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final weight = controller.latest;
    return PageList(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dateLabel(context, DateTime.now()),
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 16),
              Text(
                l.homeGreeting,
                style: Theme.of(context).textTheme.headlineLarge,
              ),
              const SizedBox(height: 8),
              Text(
                l.homeSubtitle,
                style: Theme.of(context).textTheme.bodyLarge,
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
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(
                    Icons.offline_bolt_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  Text(l.offlineLabel),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                l.latestWeight,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                weight == null
                    ? l.noWeight
                    : weightLabel(context, weight.kilograms),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (weight != null) ...[
                const SizedBox(height: 8),
                Text(
                  l.recordedOn(dateLabel(context, DateTime.parse(weight.date))),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                key: const ValueKey('home_weight'),
                onPressed: () => onNavigate(2),
                icon: const Icon(Icons.add),
                label: Text(l.openDiet),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => onNavigate(1),
                icon: const Icon(Icons.fitness_center),
                label: Text(l.openPlans),
              ),
            ],
          ),
        ),
        InfoCard(
          icon: Icons.spa_outlined,
          title: l.foundationTitle,
          body: l.foundationBody,
        ),
        if (controller.checkInFor(localDateKey(controller.now()))
            case final entry?)
          InfoCard(
            icon: Icons.task_alt,
            title: l.checkInTitle,
            body: checkInLabel(l, entry),
          ),
        if (controller.activePlan case final plan?)
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.currentPlan,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  plan.name,
                  key: const ValueKey('home_active_plan'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(
                  scheduleLabel(
                    l,
                    controller.scheduleForDate(localDateKey(DateTime.now())),
                  ),
                ),
              ],
            ),
          ),
      ],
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

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PageList(
      children: [
        FilledButton.icon(
          key: const ValueKey('create_plan'),
          onPressed: controller.savingPlan || controller.savingSchedule
              ? null
              : () => _edit(context),
          icon: const Icon(Icons.add),
          label: Text(l.createPlan),
        ),
        Text(l.plansHelp),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(plan.name, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (plan.active)
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Icon(Icons.check_circle_outline, size: 20),
                      Text(l.currentPlan),
                    ],
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (!plan.active)
                      OutlinedButton(
                        key: ValueKey('activate_${plan.id}'),
                        onPressed:
                            controller.savingPlan || controller.savingSchedule
                            ? null
                            : () => _activate(context, plan),
                        child: Text(l.usePlan),
                      ),
                    IconButton(
                      key: ValueKey('rename_${plan.id}'),
                      onPressed:
                          controller.savingPlan || controller.savingSchedule
                          ? null
                          : () => _edit(context, plan: plan),
                      tooltip: l.renamePlan,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      key: ValueKey('delete_${plan.id}'),
                      color: Theme.of(context).colorScheme.error,
                      onPressed:
                          controller.savingPlan || controller.savingSchedule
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
                Text(
                  l.weeklyTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(l.weeklyHelp),
                const SizedBox(height: 12),
                for (var weekday = 1; weekday <= 7; weekday++)
                  ListTile(
                    key: ValueKey('weekday_$weekday'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(weekdayLabel(l, weekday)),
                    subtitle: Text(
                      scheduleLabel(l, controller.weeklySchedule(weekday)),
                    ),
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: controller.savingPlan || controller.savingSchedule
                        ? null
                        : () => showDialog<void>(
                            context: context,
                            barrierDismissible: false,
                            builder: (_) => ScheduleDialog(
                              controller: controller,
                              title: weekdayLabel(l, weekday),
                              weekday: weekday,
                              initial: controller.weeklySchedule(weekday),
                            ),
                          ),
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

class DietPage extends StatelessWidget {
  const DietPage({super.key, required this.controller});
  final AppController controller;

  Future<void> _record(BuildContext context) async {
    final date = localDateKey(DateTime.now());
    try {
      final existing = await controller.records.weightFor(date);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => WeightDialog(
          controller: controller,
          date: date,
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
    final weight = controller.latest;
    return PageList(
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.weightTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                weight == null
                    ? l.noWeight
                    : weightLabel(context, weight.kilograms),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (weight != null) ...[
                const SizedBox(height: 8),
                Text(
                  l.recordedOn(dateLabel(context, DateTime.parse(weight.date))),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const ValueKey('record_weight'),
                onPressed: () => _record(context),
                icon: const Icon(Icons.add),
                label: Text(
                  weight?.date == localDateKey(DateTime.now())
                      ? l.editWeight
                      : l.recordWeight,
                ),
              ),
            ],
          ),
        ),
        Text(l.dailyMeals, style: Theme.of(context).textTheme.titleLarge),
        for (final meal in MealType.values)
          SectionCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.restaurant_outlined),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mealLabel(l, meal),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(l.mealComingSoon),
                    ],
                  ),
                ),
              ],
            ),
          ),
        InfoCard(
          icon: Icons.calculate_outlined,
          title: l.calculationTitle,
          body: l.calculationPending,
        ),
      ],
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
    return PageList(
      controller: _scroll,
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TableCalendar<CheckIn>(
                locale: l.localeName,
                firstDay: DateTime(2000),
                lastDay: DateTime(2100, 12, 31),
                focusedDay: _focused,
                currentDay: controller.now(),
                startingDayOfWeek: StartingDayOfWeek.monday,
                rowHeight: 60,
                daysOfWeekHeight: 36,
                availableGestures: AvailableGestures.horizontalSwipe,
                headerStyle: const HeaderStyle(
                  formatButtonVisible: false,
                  titleCentered: true,
                ),
                selectedDayPredicate: (day) => isSameDay(day, _selected),
                onDaySelected: (selected, focused) => setState(() {
                  _selected = selected;
                  _focused = focused;
                }),
                onPageChanged: (focused) => setState(() => _focused = focused),
                eventLoader: (day) => [
                  ?controller.checkInFor(localDateKey(day)),
                ],
                calendarStyle: CalendarStyle(
                  selectedDecoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                  selectedTextStyle: TextStyle(
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                  todayDecoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  todayTextStyle: TextStyle(
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
                calendarBuilders: CalendarBuilders(
                  dowBuilder: (context, day) => Center(
                    child: Semantics(
                      label: weekdayLabel(l, day.weekday),
                      excludeSemantics: true,
                      child: Text(calendarWeekdayLabel(l, day.weekday)),
                    ),
                  ),
                  markerBuilder: (context, day, events) {
                    if (events.isEmpty) return null;
                    final item = events.single;
                    final selected = isSameDay(day, _selected);
                    final color = selected
                        ? Theme.of(context).colorScheme.onPrimary
                        : readableAccent(
                            Theme.of(context).colorScheme.primary,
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dateLabel(context, _selected),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                l.checkInTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (entry != null) ...[
                Text(
                  checkInLabel(l, entry),
                  key: const ValueKey('selected_checkin'),
                ),
                const SizedBox(height: 8),
                Text(l.checkInHistoryHelp),
                const SizedBox(height: 12),
                TextButton.icon(
                  key: const ValueKey('remove_checkin'),
                  onPressed: busy ? null : () => _remove(date),
                  icon: const Icon(Icons.undo),
                  label: Text(l.removeCheckIn),
                ),
              ] else ...[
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
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                l.dateScheduleTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(scheduleLabel(l, schedule)),
              const SizedBox(height: 8),
              Text(
                overridden
                    ? l.dateOverrideLabel
                    : controller.activePlan == null
                    ? l.noActiveSchedule
                    : l.weeklySource,
              ),
              const SizedBox(height: 16),
              Text(l.dateOverrideHelp),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const ValueKey('edit_date_schedule'),
                onPressed: controller.savingPlan || controller.savingSchedule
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
                  onPressed: controller.savingPlan || controller.savingSchedule
                      ? null
                      : () => _restore(date),
                  child: Text(l.restoreWeekly),
                ),
            ],
          ),
        ),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.monthCheckIns,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (monthly.isEmpty) Text(l.noMonthCheckIns),
              for (final item in monthly)
                ListTile(
                  key: ValueKey('history_${item.date}'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    item.kind == DayKind.training
                        ? Icons.task_alt
                        : Icons.spa_outlined,
                  ),
                  title: Text(dateLabel(context, DateTime.parse(item.date))),
                  subtitle: Text(checkInLabel(l, item)),
                  onTap: () => _showHistory(item),
                ),
            ],
          ),
        ),
        Text(l.calendarBody, style: Theme.of(context).textTheme.bodyLarge),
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
    return PageList(
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.languageTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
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
              Text(l.languageHelp),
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
        InfoCard(
          icon: Icons.calculate_outlined,
          title: l.calculationTitle,
          body: l.calculationPending,
        ),
        InfoCard(
          icon: Icons.palette_outlined,
          title: l.accentTitle,
          body: l.accentBody,
        ),
        FilledButton.icon(
          key: const ValueKey('edit_accent'),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => AccentColorEditor(controller: controller),
          ),
          icon: const Icon(Icons.tune),
          label: Text(l.accentAction),
        ),
      ],
    );
  }
}
