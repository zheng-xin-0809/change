import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../domain/models.dart';
import '../l10n/app_localizations.dart';
import '../services/calculation_service.dart';
import 'app_controller.dart';
import 'app_theme.dart';
import 'labels.dart';

class MealDialog extends StatefulWidget {
  const MealDialog({
    super.key,
    required this.controller,
    required this.date,
    required this.type,
    this.existing,
    this.target,
    this.alreadyLogged = MacroTargets.zero,
  });

  final AppController controller;
  final String date;
  final MealType type;
  final MealEntry? existing;
  final MacroTargets? target;
  final MacroTargets? alreadyLogged;

  @override
  State<MealDialog> createState() => _MealDialogState();
}

class _MealDialogState extends State<MealDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _food = TextEditingController(
    text: widget.existing?.foodName ?? '',
  );
  late final TextEditingController _carbs = TextEditingController(
    text: widget.existing == null ? '' : _fmt(widget.existing!.carbsG),
  );
  late final TextEditingController _protein = TextEditingController(
    text: widget.existing == null ? '' : _fmt(widget.existing!.proteinG),
  );
  late final TextEditingController _fat = TextEditingController(
    text: widget.existing == null ? '' : _fmt(widget.existing!.fatG),
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.existing?.note ?? '',
  );
  List<MealEntry> _suggestions = const [];
  bool _saving = false;
  bool _failed = false;

  static String _fmt(double value) {
    final clean = (value * 10).round() / 10;
    return clean == clean.roundToDouble()
        ? clean.toStringAsFixed(0)
        : clean.toStringAsFixed(1);
  }

  double? _parseGram(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 0;
    final value = double.tryParse(trimmed.replaceAll(',', '.'));
    if (value == null || !value.isFinite || value < 0 || value > 5000) {
      return null;
    }
    return value;
  }

  MacroTargets _draftTargets() => MacroTargets(
    carbsG: _parseGram(_carbs.text) ?? 0,
    proteinG: _parseGram(_protein.text) ?? 0,
    fatG: _parseGram(_fat.text) ?? 0,
  );

  @override
  void initState() {
    super.initState();
    if (widget.existing == null) {
      _loadSuggestions();
    }
  }

  Future<void> _loadSuggestions() async {
    try {
      final items = await widget.controller.frequentFoods(
        type: widget.type,
        limit: 6,
      );
      if (mounted && items.isNotEmpty) {
        setState(() => _suggestions = items);
      }
    } catch (_) {
      // Ignore quick-pick load failures gracefully.
    }
  }

  @override
  void dispose() {
    _food.dispose();
    _carbs.dispose();
    _protein.dispose();
    _fat.dispose();
    _note.dispose();
    super.dispose();
  }

  void _applySuggestion(MealEntry suggestion) {
    HapticFeedback.selectionClick();
    setState(() {
      _food.text = suggestion.foodName;
      _carbs.text = _fmt(suggestion.carbsG);
      _protein.text = _fmt(suggestion.proteinG);
      _fat.text = _fmt(suggestion.fatG);
      _note.text = suggestion.note;
    });
  }

  void _fillTarget(AppLocalizations l) {
    final target = widget.target;
    if (target == null) return;
    final logged = widget.alreadyLogged;
    final fillTargets = logged != null && !logged.isZero
        ? target.remainingFrom(logged)
        : target;
    HapticFeedback.selectionClick();
    setState(() {
      if (_food.text.trim().isEmpty) {
        _food.text = l.onTargetFoodName(mealLabel(l, widget.type));
      }
      _carbs.text = _fmt(fillTargets.carbsG);
      _protein.text = _fmt(fillTargets.proteinG);
      _fat.text = _fmt(fillTargets.fatG);
    });
  }

  void _scaleMacros(double factor) {
    final carbs = _parseGram(_carbs.text) ?? 0;
    final protein = _parseGram(_protein.text) ?? 0;
    final fat = _parseGram(_fat.text) ?? 0;
    double scale(double value) {
      final clamped = (value * factor).clamp(0.0, 5000.0);
      return (clamped * 10).round() / 10;
    }

    HapticFeedback.selectionClick();
    setState(() {
      _carbs.text = _fmt(scale(carbs));
      _protein.text = _fmt(scale(protein));
      _fat.text = _fmt(scale(fat));
    });
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    final entry = MealEntry(
      id: widget.existing?.id ?? '',
      date: widget.date,
      type: widget.type,
      foodName: _food.text,
      carbsG: _parseGram(_carbs.text)!,
      proteinG: _parseGram(_protein.text)!,
      fatG: _parseGram(_fat.text)!,
      note: _note.text,
    );
    try {
      await widget.controller.saveMeal(entry);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final message = AppLocalizations.of(context).mealSaved;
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
    final surface = AppSurfacePalette.of(context);
    final target = widget.target;
    final logged = widget.alreadyLogged;
    final hasLogged = logged != null && !logged.isZero;
    final draft = _draftTargets();
    final remaining = target != null && !target.isZero
        ? target.remainingFrom((logged ?? MacroTargets.zero) + draft)
        : null;

    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(
          '${widget.existing == null ? l.addMeal : l.editMeal} · ${mealLabel(l, widget.type)}',
        ),
        scrollable: true,
        content: SizedBox(
          width: 440,
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (target != null && !target.isZero) ...[
                  Text(
                    l.mealTargetValue(macrosSummaryLabel(l, target)),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    key: const ValueKey('fill_meal_target'),
                    onPressed: _saving ? null : () => _fillTarget(l),
                    child: Text(
                      hasLogged ? l.fillRemainingTarget : l.fillMealTarget,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (widget.existing == null && _suggestions.isNotEmpty) ...[
                  Text(
                    l.frequentFoodsTitle,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < _suggestions.length; i++)
                        ActionChip(
                          key: ValueKey('frequent_food_$i'),
                          label: Text(
                            _suggestions[i].foodName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onPressed: _saving
                              ? null
                              : () => _applySuggestion(_suggestions[i]),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
                Container(
                  key: const ValueKey('meal_live_preview'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: surface.cardSubtle,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: surface.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.mealLiveCalories(
                          NumberFormat(
                            '0',
                            l.localeName,
                          ).format(draft.calories.round()),
                        ),
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (remaining != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          l.mealRemainingPreview(
                            formatMacroNumber(l, remaining.carbsG),
                            formatMacroNumber(l, remaining.proteinG),
                            formatMacroNumber(l, remaining.fatG),
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (draft.carbsG > 0 ||
                    draft.proteinG > 0 ||
                    draft.fatG > 0) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l.portionScaleLabel,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      for (final preset in const [
                        (key: 'scale_meal_0.5', label: '×0.5', factor: 0.5),
                        (key: 'scale_meal_1.5', label: '×1.5', factor: 1.5),
                        (key: 'scale_meal_2', label: '×2', factor: 2.0),
                      ])
                        ActionChip(
                          key: ValueKey(preset.key),
                          visualDensity: VisualDensity.compact,
                          label: Text(preset.label),
                          onPressed: _saving
                              ? null
                              : () => _scaleMacros(preset.factor),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                TextFormField(
                  key: const ValueKey('meal_food_name'),
                  controller: _food,
                  autofocus: widget.existing == null,
                  enabled: !_saving,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l.foodName,
                    hintText: l.foodNameHint,
                    errorMaxLines: 3,
                  ),
                  validator: (value) {
                    final name = (value ?? '').trim();
                    return name.isEmpty || name.runes.length > 80
                        ? l.foodNameInvalid
                        : null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('meal_carbs'),
                  controller: _carbs,
                  enabled: !_saving,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l.macroGramField(l.carbs),
                    hintText: '0',
                    errorMaxLines: 3,
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (value) => _parseGram(value ?? '') == null
                      ? l.macroGramInvalid
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('meal_protein'),
                  controller: _protein,
                  enabled: !_saving,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l.macroGramField(l.protein),
                    hintText: '0',
                    errorMaxLines: 3,
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (value) => _parseGram(value ?? '') == null
                      ? l.macroGramInvalid
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('meal_fat'),
                  controller: _fat,
                  enabled: !_saving,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l.macroGramField(l.fat),
                    hintText: '0',
                    errorMaxLines: 3,
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (value) => _parseGram(value ?? '') == null
                      ? l.macroGramInvalid
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('meal_note'),
                  controller: _note,
                  enabled: !_saving,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: l.note,
                    hintText: l.noteHint,
                    errorMaxLines: 3,
                  ),
                  validator: (value) => (value ?? '').trim().runes.length > 200
                      ? l.noteInvalid
                      : null,
                  onFieldSubmitted: (_) => _save(),
                ),
                if (_failed) ...[
                  const SizedBox(height: 12),
                  Text(
                    l.saveFailed,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
                if (_saving)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: LinearProgressIndicator(),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('cancel_meal'),
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const ValueKey('save_meal'),
            onPressed: _saving ? null : _save,
            child: Text(l.save),
          ),
        ],
      ),
    );
  }
}
