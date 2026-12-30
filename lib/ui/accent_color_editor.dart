import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/accent_color.dart';
import '../l10n/app_localizations.dart';
import 'app_controller.dart';
import 'app_theme.dart';
import 'motion.dart';

class AccentColorEditor extends StatefulWidget {
  const AccentColorEditor({super.key, required this.controller});
  final AppController controller;
  @override
  State<AccentColorEditor> createState() => _AccentColorEditorState();
}

class _AccentColorEditorState extends State<AccentColorEditor> {
  late int _red = widget.controller.accentColor.red;
  late int _green = widget.controller.accentColor.green;
  late int _blue = widget.controller.accentColor.blue;
  late final TextEditingController _hex = TextEditingController(
    text: widget.controller.accentColor.hex,
  );
  bool _saving = false;
  String? _error;

  AccentColor get _color => AccentColor.fromRgb(_red, _green, _blue)!;

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _setRgb({int? red, int? green, int? blue}) {
    setState(() {
      _red = red ?? _red;
      _green = green ?? _green;
      _blue = blue ?? _blue;
      _hex.text = _color.hex;
      _error = null;
    });
  }

  void _selectPreset(AccentColor preset) {
    if (_saving) return;
    HapticFeedback.selectionClick();
    _setRgb(red: preset.red, green: preset.green, blue: preset.blue);
  }

  void _setHex(String value) {
    final parsed = AccentColor.parse(value);
    setState(() {
      _error = parsed == null
          ? AppLocalizations.of(context).accentHexInvalid
          : null;
      if (parsed != null) {
        _red = parsed.red;
        _green = parsed.green;
        _blue = parsed.blue;
      }
    });
  }

  Future<void> _save() async {
    if (_error != null || _saving || widget.controller.savingAccent) return;
    setState(() => _saving = true);
    try {
      await widget.controller.setAccent(_color);
      HapticFeedback.lightImpact();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = AppLocalizations.of(context).accentSaveFailed;
        });
      }
    }
  }

  Widget _buildPresetGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 192 && presetAccentColors.length == 8) {
          return Column(
            children: [
              for (var row = 0; row < 2; row++) ...[
                if (row > 0) const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var col = 0; col < 4; col++)
                      _buildSwatch(presetAccentColors[row * 4 + col]),
                  ],
                ),
              ],
            ],
          );
        }
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final preset in presetAccentColors) _buildSwatch(preset),
          ],
        );
      },
    );
  }

  Widget _buildSwatch(AccentColor preset) => _PresetSwatch(
    key: ValueKey('swatch_${preset.hex}'),
    preset: preset,
    selected: preset == _color,
    onTap: _saving ? null : () => _selectPreset(preset),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final surface = AppSurfacePalette.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final color = Color(_color.argb);
    final onAccent = textOnAccent(color);
    final softBg = color.withValues(alpha: isDark ? 0.24 : 0.14);
    final softFg = isDark
        ? theme.colorScheme.onSurface
        : readableAccent(color, surface.cardSubtle);
    final duration = motionDuration(context, const Duration(milliseconds: 180));
    final busy = _saving || widget.controller.savingAccent;

    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(l.accentTitle),
        content: SingleChildScrollView(
          child: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedContainer(
                  key: const ValueKey('accent_preview'),
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: surface.cardSubtle,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: color.withValues(alpha: isDark ? 0.42 : 0.28),
                    ),
                  ),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: color.withValues(alpha: 0.26),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Text(
                          l.accentPreview,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: onAccent,
                          ),
                        ),
                      ),
                      AnimatedContainer(
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: softBg,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: color.withValues(alpha: isDark ? 0.4 : 0.25),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: duration,
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _color.hex,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: softFg,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(l.accentPresets, style: theme.textTheme.titleSmall),
                const SizedBox(height: 10),
                _buildPresetGrid(),
                const SizedBox(height: 20),
                TextField(
                  key: const ValueKey('accent_hex'),
                  controller: _hex,
                  enabled: !_saving,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: l.accentHex,
                    errorText: _error,
                  ),
                  onChanged: _setHex,
                ),
                const SizedBox(height: 16),
                for (final item in [
                  (
                    l.accentRed,
                    _red,
                    (int value) => _setRgb(red: value),
                    'red',
                    const Color(0xFFDC2626),
                  ),
                  (
                    l.accentGreen,
                    _green,
                    (int value) => _setRgb(green: value),
                    'green',
                    const Color(0xFF16A34A),
                  ),
                  (
                    l.accentBlue,
                    _blue,
                    (int value) => _setRgb(blue: value),
                    'blue',
                    const Color(0xFF2563EB),
                  ),
                ])
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${item.$1}: ${item.$2}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: item.$5.withValues(
                                alpha: isDark ? 0.24 : 0.12,
                              ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${item.$2}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: isDark
                                    ? theme.colorScheme.onSurface
                                    : item.$5,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      SliderTheme(
                        data: theme.sliderTheme.copyWith(
                          activeTrackColor: item.$5,
                          inactiveTrackColor: surface.border,
                          thumbColor: item.$5,
                          trackHeight: 6,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 9,
                          ),
                        ),
                        child: Slider(
                          key: ValueKey('accent_${item.$4}'),
                          value: item.$2.toDouble(),
                          min: 0,
                          max: 255,
                          divisions: 255,
                          onChanged: _saving
                              ? null
                              : (value) => item.$3(value.round()),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const ValueKey('save_accent'),
            onPressed: busy ? null : _save,
            child: Text(l.save),
          ),
        ],
      ),
    );
  }
}

class _PresetSwatch extends StatelessWidget {
  const _PresetSwatch({
    super.key,
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final AccentColor preset;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final swatchColor = Color(preset.argb);
    final duration = motionDuration(context, const Duration(milliseconds: 160));
    return Semantics(
      button: true,
      selected: selected,
      label: preset.hex,
      child: SizedBox(
        width: 48,
        height: 48,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Center(
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: swatchColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? Theme.of(context).colorScheme.surface
                      : Colors.transparent,
                  width: 2.5,
                ),
                boxShadow: [
                  if (selected)
                    BoxShadow(
                      color: swatchColor.withValues(alpha: 0.45),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                ],
              ),
              child: selected
                  ? Icon(
                      Icons.check,
                      size: 18,
                      color: textOnAccent(swatchColor),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
