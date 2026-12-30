import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../services/backup_service.dart';
import 'app_controller.dart';
import 'app_theme.dart';
import 'motion.dart';

class BackupDialog extends StatefulWidget {
  const BackupDialog({super.key, required this.controller});

  final AppController controller;

  @override
  State<BackupDialog> createState() => _BackupDialogState();
}

class _BackupDialogState extends State<BackupDialog> {
  final TextEditingController _input = TextEditingController();
  BackupPayload? _snapshot;
  bool _loadingSnapshot = true;
  bool _snapshotFailed = false;
  BackupPayload? _preview;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSnapshot();
  }

  Future<void> _loadSnapshot() async {
    try {
      final snapshot = await widget.controller.buildBackupSnapshot();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _loadingSnapshot = false;
        _snapshotFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingSnapshot = false;
        _snapshotFailed = true;
      });
    }
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _exportAndCopy() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final json = await widget.controller.exportBackupJson();
      await Clipboard.setData(ClipboardData(text: json));
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      showFeedbackSnackBar(context, AppLocalizations.of(context).backupCopied);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = AppLocalizations.of(context).loadFailed);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _onInputChanged(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _preview = null;
        _error = null;
      });
      return;
    }
    try {
      final parsed = parseBackup(trimmed);
      setState(() {
        _preview = parsed;
        _error = null;
      });
    } catch (_) {
      setState(() {
        _preview = null;
        _error = AppLocalizations.of(context).backupInvalidJson;
      });
    }
  }

  Future<void> _confirmAndRestore() async {
    if (_busy) return;
    final l = AppLocalizations.of(context);
    final raw = _input.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _preview = null;
        _error = l.backupInvalidJson;
      });
      return;
    }

    final BackupPayload parsed;
    try {
      parsed = parseBackup(raw);
    } catch (_) {
      setState(() {
        _preview = null;
        _error = l.backupInvalidJson;
      });
      return;
    }

    setState(() {
      _preview = parsed;
      _error = null;
    });

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l.backupRestoreConfirmTitle),
        content: Text(
          l.backupRestoreConfirmBody(
            parsed.plans.length,
            parsed.weights.length,
            parsed.meals.length,
            parsed.checkIns.length,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const ValueKey('confirm_restore_backup'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l.backupRestoreAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.controller.importBackupJson(raw);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      final message = AppLocalizations.of(context).backupRestored;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop(true);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    } on FormatException {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = AppLocalizations.of(context).backupInvalidJson;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = AppLocalizations.of(context).backupParseFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final palette = AppSurfacePalette.of(context);
    final accent = readableAccent(theme.colorScheme.primary, palette.card);
    final snapshot = _snapshot;
    final preview = _preview;

    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        title: Text(l.backupTitle),
        scrollable: true,
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.backupSubtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              Text(l.backupExportTitle, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.cardSubtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.border),
                ),
                child: _loadingSnapshot
                    ? const LinearProgressIndicator()
                    : _snapshotFailed || snapshot == null
                    ? Text(
                        l.loadFailed,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      )
                    : Text(
                        l.backupSummary(
                          snapshot.plans.length,
                          snapshot.weights.length,
                          snapshot.meals.length,
                          snapshot.checkIns.length,
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  key: const ValueKey('copy_backup_json'),
                  onPressed: _busy ? null : _exportAndCopy,
                  icon: const Icon(Icons.copy_all_rounded, size: 18),
                  label: Text(l.backupCopyJson),
                ),
              ),
              const SizedBox(height: 18),
              const Divider(),
              const SizedBox(height: 16),
              Text(l.backupRestoreTitle, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('backup_json_input'),
                controller: _input,
                enabled: !_busy,
                minLines: 3,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: l.backupRestoreHint,
                  errorText: _error,
                  errorMaxLines: 3,
                ),
                onChanged: _onInputChanged,
              ),
              if (preview != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.cardSubtle,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: accent.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.fact_check_outlined,
                          size: 18,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l.backupSummary(
                            preview.plans.length,
                            preview.weights.length,
                            preview.meals.length,
                            preview.checkIns.length,
                          ),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('restore_backup_button'),
                  onPressed: _busy ? null : _confirmAndRestore,
                  child: Text(l.backupRestoreAction),
                ),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: LinearProgressIndicator(),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
        ],
      ),
    );
  }
}
