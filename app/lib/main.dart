import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'l10n/app_localizations.dart';
import 'screens/home_screen.dart';
import 'services/locale_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: kSupabaseUrl,
    publishableKey: kSupabasePublishableKey,
  );
  // Anonym først (05 §3): ingen registrering for å spille. Sesjonen
  // persisteres av supabase_flutter, så user_id/streak overlever restart.
  final auth = Supabase.instance.client.auth;
  if (auth.currentSession == null) {
    try {
      await auth.signInAnonymously();
    } catch (_) {
      // Offline første gang: appen åpner likevel; API-kall gir feilskjerm
      // med retry, og interceptoren prøver ny innlogging ved neste kall.
    }
  }
  final localeController = await LocaleController.load();
  runApp(KapApp(localeController: localeController));
}

/// Root of the M.O.A.T. app.
///
/// Opens on Hjem (streak, dagens tilstand, historikk); Dagens runde pushes
/// from there. State management (Riverpod) and the full theme layer come
/// later (06 §14).
///
/// English is the default language; a toggle on the home screen switches to
/// Norwegian and the choice persists via [LocaleController] (docs/i18n.md).
class KapApp extends StatelessWidget {
  const KapApp({super.key, required this.localeController});

  final LocaleController localeController;

  // Placeholder seed colour (06 §14: calm fintech, dark-first, no neon).
  static const Color _seed = Color(0xFF1E5AA8);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: localeController,
      builder: (context, _) => MaterialApp(
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        debugShowCheckedModeBanner: false,
        locale: localeController.value,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: _seed),
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: _seed,
            brightness: Brightness.dark,
          ),
        ),
        themeMode: ThemeMode.dark, // dark-first per 06 §14
        home: HomeScreen(localeController: localeController),
      ),
    );
  }
}
