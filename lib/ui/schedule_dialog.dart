import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../l10n/app_localizations.dart';
import 'app_controller.dart';
import 'labels.dart';

class ScheduleDialog extends StatefulWidget {
  const ScheduleDialog({
    super.key,
    required this.controller,
    required this.title,
    this.weekday,
    this.date,
    this.initial,
    this.presetKind,
    this.presetTime,
  });
  final AppController controller;
  final String title;
  final int? weekday;
  final String? date;
  final DaySchedule? initial;
  final DayKind? presetKind;
  final TrainingTime? presetTime;

  @override
  State<ScheduleDialog> createState() => _ScheduleDialogState();
}

class _ScheduleDialogState extends State<ScheduleDialog> {
  late DayKind _kind =
      widget.presetKind ?? widget.initial?.kind ?? DayKind.rest;
  late TrainingTime _time =
      widget.presetTime ?? widget.initial?.time ?? TrainingTime.afterBreakfast;
  late final Set<BodyPart> _parts = {...?widget.initial?.bodyParts};
  bool _saving = false;
  bool _invalidParts = false;
  bool _failed = false;

  Future<void> _save() async {
    if (_saving) return;
    if (_kind == DayKind.training && _parts.isEmpty) {
      setState(() => _invalidParts = true);
      return;
    }
    setState(() {
      _saving = true;
      _failed = false;
    });
    final schedule = DaySchedule(
      kind: _kind,
      time: _kind == DayKind.training ? _time : null,
      bodyParts: _kind == DayKind.training
          ? BodyPart.values.where(_parts.contains).toList()
          : const [],
      exerciseIds: _kind == DayKind.training
          ? widget.initial?.exerciseIds ?? const []
          : const [],
    );
    try {
      if (widget.date case final date?) {
        await widget.controller.saveDateSchedule(date, schedule);
      } else {
        await widget.controller.saveWeeklySchedule(widget.weekday!, schedule);
      }
      if (!mounted) return;
      final message = AppLocalizations.of(context).scheduleSaved;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(widget.title),
        scrollable: true,
        content: SizedBox(
          width: 440,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.date == null ? l.weeklyEditHelp : l.dateOverrideHelp),
              const SizedBox(height: 20),
              Text(l.dayKindTitle, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final kind in DayKind.values)
                    ChoiceChip(
                      key: ValueKey('kind_${kind.name}'),
                      label: Text(
                        kind == DayKind.training ? l.kindTraining : l.kindRest,
                      ),
                      selected: _kind == kind,
                      onSelected: _saving
                          ? null
                          : (_) => setState(() {
                              _kind = kind;
                              _invalidParts = false;
                            }),
                    ),
                ],
              ),
              if (_kind == DayKind.training) ...[
                const SizedBox(height: 20),
                Text(l.trainingSlots, style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final time in TrainingTime.values)
                      ChoiceChip(
                        key: ValueKey('time_${time.id}'),
                        label: Text(timeLabel(l, time)),
                        selected: _time == time,
                        onSelected: _saving
                            ? null
                            : (_) => setState(() => _time = time),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(l.bodyPartsTitle, style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final part in BodyPart.values)
                      FilterChip(
                        key: ValueKey('part_${part.id}'),
                        label: Text(bodyPartLabel(l, part)),
                        selected: _parts.contains(part),
                        onSelected: _saving
                            ? null
                            : (selected) => setState(() {
                                selected
                                    ? _parts.add(part)
                                    : _parts.remove(part);
                                _invalidParts = _parts.isEmpty;
                              }),
                      ),
                  ],
                ),
                if (_invalidParts)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      l.schedulePartsRequired,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
              ],
              if (_failed)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    l.saveFailed,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              if (_saving)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: LinearProgressIndicator(),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('cancel_schedule'),
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const ValueKey('save_schedule'),
            onPressed: _saving ? null : _save,
            child: Text(l.save),
          ),
        ],
      ),
    );
  }
}
