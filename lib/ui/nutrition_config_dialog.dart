import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/models.dart';
import '../domain/nutrition_config.dart';
import '../l10n/app_localizations.dart';
import '../services/calculation_service.dart';
import 'app_controller.dart';
import 'app_theme.dart';
import 'labels.dart';
import 'visual_widgets.dart';

class NutritionConfigDialog extends StatefulWidget {
  const NutritionConfigDialog({
    super.key,
    required this.controller,
    this.initialScenario,
  });

  final AppController controller;
  final AllocationScenario? initialScenario;

  @override
  State<NutritionConfigDialog> createState() => _NutritionConfigDialogState();
}

class _NutritionConfigDialogState extends State<NutritionConfigDialog> {
  late AllocationScenario _scenario =
      widget.initialScenario ?? AllocationScenario.beforeLunch;
  late final TextEditingController _tCarbs;
  late final TextEditingController _tProtein;
  late final TextEditingController _tFat;
  late final TextEditingController _rCarbs;
  late final TextEditingController _rProtein;
  late final TextEditingController _rFat;
  late Map<AllocationScenario, Map<MealType, MealShare>> _splits;
  final Map<
    MealType,
    ({
      TextEditingController c,
      TextEditingController p,
      TextEditingController f,
    })
  >
  _mealFields = {};

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final config = widget.controller.nutritionConfig;
    _tCarbs = TextEditingController(
      text: _fmtRate(config.trainingRates.carbsPerKg),
    );
    _tProtein = TextEditingController(
      text: _fmtRate(config.trainingRates.proteinPerKg),
    );
    _tFat = TextEditingController(
      text: _fmtRate(config.trainingRates.fatPerKg),
    );
    _rCarbs = TextEditingController(
      text: _fmtRate(config.restRates.carbsPerKg),
    );
    _rProtein = TextEditingController(
      text: _fmtRate(config.restRates.proteinPerKg),
    );
    _rFat = TextEditingController(text: _fmtRate(config.restRates.fatPerKg));
    _splits = _copySplits(config);
    for (final type in MealType.values) {
      final share = _splits[_scenario]![type]!;
      _mealFields[type] = (
        c: TextEditingController(text: '${share.carbsPercent}'),
        p: TextEditingController(text: '${share.proteinPercent}'),
        f: TextEditingController(text: '${share.fatPercent}'),
      );
    }
  }

  static String _fmtRate(double value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';

  static Map<AllocationScenario, Map<MealType, MealShare>> _copySplits(
    NutritionConfig config,
  ) => {
    for (final scenario in AllocationScenario.values)
      scenario: {
        for (final type in MealType.values)
          type: config.splitFor(scenario).forMeal(type),
      },
  };

  @override
  void dispose() {
    for (final c in [_tCarbs, _tProtein, _tFat, _rCarbs, _rProtein, _rFat]) {
      c.dispose();
    }
    for (final fields in _mealFields.values) {
      fields.c.dispose();
      fields.p.dispose();
      fields.f.dispose();
    }
    super.dispose();
  }

  double? _parseRate(String raw) {
    final value = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (value == null || !value.isFinite || value < 0 || value > 20) {
      return null;
    }
    return value;
  }

  int? _parsePercent(String raw) {
    final value = int.tryParse(raw.trim());
    if (value == null || value < 0 || value > 100) return null;
    return value;
  }

  bool _syncCurrentScenarioToMap() {
    final updated = <MealType, MealShare>{};
    for (final type in MealType.values) {
      final fields = _mealFields[type]!;
      final c = _parsePercent(fields.c.text);
      final p = _parsePercent(fields.p.text);
      final f = _parsePercent(fields.f.text);
      if (c == null || p == null || f == null) return false;
      updated[type] = MealShare(
        carbsPercent: c,
        proteinPercent: p,
        fatPercent: f,
      );
    }
    _splits[_scenario] = updated;
    return true;
  }

  void _loadScenarioToFields(AllocationScenario scenario) {
    for (final type in MealType.values) {
      final share = _splits[scenario]![type]!;
      final fields = _mealFields[type]!;
      fields.c.text = '${share.carbsPercent}';
      fields.p.text = '${share.proteinPercent}';
      fields.f.text = '${share.fatPercent}';
    }
  }

  void _selectScenario(AllocationScenario next) {
    if (next == _scenario) return;
    if (!_syncCurrentScenarioToMap()) {
      setState(
        () => _error = AppLocalizations.of(context).nutritionPercentInvalid,
      );
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _scenario = next;
      _error = null;
      _loadScenarioToFields(next);
    });
  }

  MacroTargets? _previewDaily(double weightKg) {
    final isRest = _scenario == AllocationScenario.rest;
    final c = _parseRate(isRest ? _rCarbs.text : _tCarbs.text);
    final p = _parseRate(isRest ? _rProtein.text : _tProtein.text);
    final f = _parseRate(isRest ? _rFat.text : _tFat.text);
    if (c == null || p == null || f == null) return null;
    final rates = MacroRates(carbsPerKg: c, proteinPerKg: p, fatPerKg: f);
    final config = NutritionConfig(
      trainingRates: isRest ? NutritionConfig.defaults.trainingRates : rates,
      restRates: isRest ? rates : NutritionConfig.defaults.restRates,
      splits: NutritionConfig.defaults.splits,
    );
    final schedule = switch (_scenario) {
      AllocationScenario.rest => const DaySchedule(kind: DayKind.rest),
      AllocationScenario.afterBreakfast => const DaySchedule(
        kind: DayKind.training,
        time: TrainingTime.afterBreakfast,
        bodyParts: [BodyPart.chest],
      ),
      AllocationScenario.beforeLunch => const DaySchedule(
        kind: DayKind.training,
        time: TrainingTime.beforeLunch,
        bodyParts: [BodyPart.chest],
      ),
      AllocationScenario.beforeDinner => const DaySchedule(
        kind: DayKind.training,
        time: TrainingTime.beforeDinner,
        bodyParts: [BodyPart.chest],
      ),
      AllocationScenario.afterDinner => const DaySchedule(
        kind: DayKind.training,
        time: TrainingTime.afterDinner,
        bodyParts: [BodyPart.chest],
      ),
    };
    return const ConfigurableCalculationService()
        .calculateForSchedule(
          weightKg: weightKg,
          schedule: schedule,
          config: config,
        )
        .daily;
  }

  void _resetDefaults() {
    HapticFeedback.selectionClick();
    final d = NutritionConfig.defaults;
    setState(() {
      _tCarbs.text = _fmtRate(d.trainingRates.carbsPerKg);
      _tProtein.text = _fmtRate(d.trainingRates.proteinPerKg);
      _tFat.text = _fmtRate(d.trainingRates.fatPerKg);
      _rCarbs.text = _fmtRate(d.restRates.carbsPerKg);
      _rProtein.text = _fmtRate(d.restRates.proteinPerKg);
      _rFat.text = _fmtRate(d.restRates.fatPerKg);
      _splits = _copySplits(d);
      _loadScenarioToFields(_scenario);
      _error = null;
    });
  }

  ({int carbs, int protein, int fat}) _currentTotals() {
    var carbs = 0;
    var protein = 0;
    var fat = 0;
    for (final type in MealType.values) {
      final fields = _mealFields[type]!;
      carbs += int.tryParse(fields.c.text.trim()) ?? 0;
      protein += int.tryParse(fields.p.text.trim()) ?? 0;
      fat += int.tryParse(fields.f.text.trim()) ?? 0;
    }
    return (carbs: carbs, protein: protein, fat: fat);
  }

  Future<void> _save() async {
    if (_saving) return;
    final l = AppLocalizations.of(context);
    final tc = _parseRate(_tCarbs.text);
    final tp = _parseRate(_tProtein.text);
    final tf = _parseRate(_tFat.text);
    final rc = _parseRate(_rCarbs.text);
    final rp = _parseRate(_rProtein.text);
    final rf = _parseRate(_rFat.text);
    if ([tc, tp, tf, rc, rp, rf].any((v) => v == null)) {
      setState(() => _error = l.nutritionRateInvalid);
      return;
    }
    if (!_syncCurrentScenarioToMap()) {
      setState(() => _error = l.nutritionPercentInvalid);
      return;
    }
    final builtSplits = <AllocationScenario, MealSplit>{};
    for (final scenario in AllocationScenario.values) {
      final split = MealSplit(_splits[scenario]!);
      if (split.carbsTotal != 100 ||
          split.proteinTotal != 100 ||
          split.fatTotal != 100) {
        setState(() {
          _scenario = scenario;
          _loadScenarioToFields(scenario);
          _error = l.nutritionSplitSumInvalid;
        });
        return;
      }
      builtSplits[scenario] = split;
    }

    final config = NutritionConfig(
      trainingRates: MacroRates(
        carbsPerKg: tc!,
        proteinPerKg: tp!,
        fatPerKg: tf!,
      ),
      restRates: MacroRates(carbsPerKg: rc!, proteinPerKg: rp!, fatPerKg: rf!),
      splits: builtSplits,
    );

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.setNutritionConfig(config);
      if (!mounted) return;
      final message = l.nutritionFormulaSaved;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = l.saveFailed;
        });
      }
    }
  }

  Widget _rateField({
    required Key fieldKey,
    required TextEditingController controller,
    required String label,
  }) => TextField(
    key: fieldKey,
    controller: controller,
    enabled: !_saving,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    textInputAction: TextInputAction.next,
    decoration: InputDecoration(labelText: label, isDense: true),
    onChanged: (_) => setState(() => _error = null),
  );

  Widget _percentField({
    required Key fieldKey,
    required TextEditingController controller,
    required String label,
  }) => TextField(
    key: fieldKey,
    controller: controller,
    enabled: !_saving,
    keyboardType: TextInputType.number,
    textInputAction: TextInputAction.next,
    decoration: InputDecoration(labelText: label, isDense: true),
    onChanged: (_) => setState(() => _error = null),
  );

  Widget _errorBanner(ThemeData theme, {Key? bannerKey}) => Container(
    key: bannerKey,
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: theme.colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.error_outline_rounded,
          size: 18,
          color: theme.colorScheme.onErrorContainer,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _error!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onErrorContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final surface = AppSurfacePalette.of(context);
    final totals = _currentTotals();
    final totalsValid =
        totals.carbs == 100 && totals.protein == 100 && totals.fat == 100;
    final previewWeight = widget.controller.latest?.kilograms ?? 70.0;
    final previewDaily = _previewDaily(previewWeight);

    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        title: Text(l.nutritionFormulaTitle),
        scrollable: true,
        content: SizedBox(
          width: 440,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.nutritionFormulaHelp),
              if (previewDaily != null) ...[
                const SizedBox(height: 14),
                Container(
                  key: const ValueKey('formula_live_preview'),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: surface.cardSubtle,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: surface.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${l.livePreviewTitle(formatMacroNumber(l, previewWeight))} · ${scenarioLabel(l, _scenario)}',
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${caloriesSummaryLabel(l, previewDaily)} · ${macrosSummaryLabel(l, previewDaily)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      MacroSplitBar(targets: previewDaily),
                    ],
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                _errorBanner(
                  theme,
                  bannerKey: const ValueKey('nutrition_config_error'),
                ),
              ],
              const SizedBox(height: 16),
              Text(l.trainingDayRates, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              _rateField(
                fieldKey: const ValueKey('rate_training_carbs'),
                controller: _tCarbs,
                label: l.carbs,
              ),
              const SizedBox(height: 8),
              _rateField(
                fieldKey: const ValueKey('rate_training_protein'),
                controller: _tProtein,
                label: l.protein,
              ),
              const SizedBox(height: 8),
              _rateField(
                fieldKey: const ValueKey('rate_training_fat'),
                controller: _tFat,
                label: l.fat,
              ),
              const SizedBox(height: 16),
              Text(l.restDayRates, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              _rateField(
                fieldKey: const ValueKey('rate_rest_carbs'),
                controller: _rCarbs,
                label: l.carbs,
              ),
              const SizedBox(height: 8),
              _rateField(
                fieldKey: const ValueKey('rate_rest_protein'),
                controller: _rProtein,
                label: l.protein,
              ),
              const SizedBox(height: 8),
              _rateField(
                fieldKey: const ValueKey('rate_rest_fat'),
                controller: _rFat,
                label: l.fat,
              ),
              const SizedBox(height: 20),
              Text(l.mealAllocationTitle, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final scenario in AllocationScenario.values)
                    ChoiceChip(
                      key: ValueKey('scenario_${scenario.id}'),
                      label: Text(scenarioLabel(l, scenario)),
                      selected: _scenario == scenario,
                      onSelected: _saving
                          ? null
                          : (_) => _selectScenario(scenario),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l.splitTotals(totals.carbs, totals.protein, totals.fat),
                key: const ValueKey('split_totals'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: totalsValid ? null : theme.colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              for (final type in MealType.values) ...[
                Text(mealLabel(l, type), style: theme.textTheme.titleSmall),
                const SizedBox(height: 6),
                _percentField(
                  fieldKey: ValueKey('split_${type.id}_carbs'),
                  controller: _mealFields[type]!.c,
                  label: l.macroPercentField(l.carbs),
                ),
                const SizedBox(height: 6),
                _percentField(
                  fieldKey: ValueKey('split_${type.id}_protein'),
                  controller: _mealFields[type]!.p,
                  label: l.macroPercentField(l.protein),
                ),
                const SizedBox(height: 6),
                _percentField(
                  fieldKey: ValueKey('split_${type.id}_fat'),
                  controller: _mealFields[type]!.f,
                  label: l.macroPercentField(l.fat),
                ),
                const SizedBox(height: 12),
              ],
              if (_error != null) ...[
                const SizedBox(height: 4),
                _errorBanner(theme),
                const SizedBox(height: 8),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const ValueKey('reset_nutrition_config'),
                  onPressed: _saving ? null : _resetDefaults,
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: Text(l.resetDefaults),
                ),
              ),
              if (_saving)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: LinearProgressIndicator(),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('cancel_nutrition_config'),
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const ValueKey('save_nutrition_config'),
            onPressed: _saving ? null : _save,
            child: Text(l.save),
          ),
        ],
      ),
    );
  }
}
