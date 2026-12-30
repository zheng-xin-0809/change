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
    if (_error != null) return;
    try {
      await widget.controller.setAccent(_color);
      HapticFeedback.lightImpact();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() => _error = AppLocalizations.of(context).accentSaveFailed);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final color = Color(_color.argb);
    final duration = motionDuration(context, const Duration(milliseconds: 180));

    return AlertDialog(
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
                height: 68,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.28),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      l.accentPreview,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: textOnAccent(color),
                      ),
                    ),
                    Text(
                      _color.hex,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: textOnAccent(color).withValues(alpha: 0.85),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(l.accentPresets, style: theme.textTheme.titleSmall),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final preset in presetAccentColors)
                    _PresetSwatch(
                      key: ValueKey('swatch_${preset.hex}'),
                      preset: preset,
                      selected: preset == _color,
                      onTap: () => _selectPreset(preset),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                key: const ValueKey('accent_hex'),
                controller: _hex,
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
                    Text('${item.$1}: ${item.$2}'),
                    SliderTheme(
                      data: theme.sliderTheme.copyWith(
                        activeTrackColor: item.$5,
                        thumbColor: item.$5,
                      ),
                      child: Slider(
                        key: ValueKey('accent_${item.$4}'),
                        value: item.$2.toDouble(),
                        min: 0,
                        max: 255,
                        divisions: 255,
                        onChanged: (value) => item.$3(value.round()),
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
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const ValueKey('save_accent'),
          onPressed: widget.controller.savingAccent ? null : _save,
          child: Text(l.save),
        ),
      ],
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
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final swatchColor = Color(preset.argb);
    final duration = motionDuration(context, const Duration(milliseconds: 160));
    return Semantics(
      button: true,
      selected: selected,
      label: preset.hex,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: swatchColor,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? Colors.white : Colors.transparent,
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
              ? Icon(Icons.check, size: 18, color: textOnAccent(swatchColor))
              : null,
        ),
      ),
    );
  }
}
