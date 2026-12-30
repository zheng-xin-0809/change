import 'package:flutter/material.dart';

import '../domain/accent_color.dart';
import '../l10n/app_localizations.dart';
import 'app_controller.dart';
import 'app_theme.dart';
import 'pages.dart';

/// Chinese Android locales (including region variants) use zh. All other
/// languages fall back to English. A null app locale follows system changes.
Locale resolveSupportedLocale(
  List<Locale>? locales,
  Iterable<Locale> supported,
) {
  final language = locales?.isNotEmpty == true
      ? locales!.first.languageCode
      : 'en';
  return Locale(language == 'zh' ? 'zh' : 'en');
}

/// Caches the computed light/dark [ThemeData] pair per [AccentColor] so
/// frequent controller updates do not recompute [ColorScheme.fromSeed].
class _ThemeCache {
  AccentColor? _accent;
  ThemeData? _light;
  ThemeData? _dark;

  ({ThemeData light, ThemeData dark}) resolve(AccentColor accent) {
    if (_accent != accent || _light == null || _dark == null) {
      _accent = accent;
      _light = buildAppTheme(accent, brightness: Brightness.light);
      _dark = buildAppTheme(accent, brightness: Brightness.dark);
    }
    return (light: _light!, dark: _dark!);
  }
}

class FitNotesApp extends StatefulWidget {
  const FitNotesApp({super.key, required this.controller});
  final AppController controller;

  @override
  State<FitNotesApp> createState() => _FitNotesAppState();
}

class _FitNotesAppState extends State<FitNotesApp> {
  final _ThemeCache _themeCache = _ThemeCache();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, child) {
      final themes = _themeCache.resolve(widget.controller.accentColor);
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        locale: widget.controller.locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        localeListResolutionCallback: resolveSupportedLocale,
        theme: themes.light,
        darkTheme: themes.dark,
        themeMode: widget.controller.themeMode,
        themeAnimationDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
        home: widget.controller.ready
            ? AppShell(controller: widget.controller)
            : _Startup(controller: widget.controller),
      );
    },
  );
}

class _Startup extends StatelessWidget {
  const _Startup({required this.controller});
  final AppController controller;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (controller.startupFailed) ...[
                  const Icon(Icons.folder_off_outlined, size: 48),
                  const SizedBox(height: 16),
                  Text(
                    l.startupFailed,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  Text(l.startupFailedBody),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: controller.initialize,
                    child: Text(l.retry),
                  ),
                ] else ...[
                  const CircularProgressIndicator(),
                  const SizedBox(height: 20),
                  Text(l.loading),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
