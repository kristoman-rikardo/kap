import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'l10n/app_localizations.dart';
import 'screens/home_screen.dart';
import 'services/api_client.dart';
import 'services/first_time.dart';
import 'services/locale_controller.dart';
import 'services/sfx.dart';
import 'theme/moat.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ApiClient? api;
  if (kLocalPlay) {
    // ?user=name in the web address gives each test player their own career.
    final user = Uri.base.queryParameters['user'] ?? 'local';
    api = ApiClient(tokenProvider: () async => user);
    SemanticsBinding.instance.ensureSemantics();
  } else {
    await _signIn();
  }
  await initializeDateFormatting();
  await Sfx.init();
  await FirstTime.load();
  final localeController = await LocaleController.load();
  runApp(MoatApp(localeController: localeController, apiClient: api));
}

/// Anonymous first (05 §3): nobody signs up to play. The session is persisted
/// by supabase_flutter, so the user id and streak survive a restart.
Future<void> _signIn() async {
  await Supabase.initialize(url: kSupabaseUrl, publishableKey: kSupabasePublishableKey);
  final auth = Supabase.instance.client.auth;
  if (auth.currentSession == null) {
    try {
      await auth.signInAnonymously();
    } catch (_) {
      // Offline the first time: the app still opens, and the API client tries
      // again on the next call.
    }
  }
}

/// Root of the app. English is the default; the switch on the desk changes to
/// Norwegian and is remembered (docs/i18n.md).
class MoatApp extends StatelessWidget {
  const MoatApp({super.key, required this.localeController, this.apiClient});

  final LocaleController localeController;
  final ApiClient? apiClient;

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
        theme: Moat.theme(),
        home: HomeScreen(localeController: localeController, apiClient: apiClient),
      ),
    );
  }
}
