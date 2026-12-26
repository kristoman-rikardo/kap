import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/number_format.dart';
import '../models/me_stats.dart';
import '../services/api_client.dart';
import '../services/first_time.dart';
import '../services/locale_controller.dart';
import '../services/sfx.dart';
import '../theme/moat.dart';
import '../widgets/desk.dart';
import '../widgets/redaction.dart';
import 'round_screen.dart';

/// Home is the desk between rounds: today's folder and the logbook. Reloads
/// when a round closes, so a played round shows up at once.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.apiClient, this.localeController});

  /// Injectable so tests can supply fake stats without networking.
  final ApiClient? apiClient;

  /// Falls back to an unpersisted English controller in tests.
  final LocaleController? localeController;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final ApiClient _api = widget.apiClient ?? ApiClient();
  late final LocaleController _locale =
      widget.localeController ?? LocaleController(const Locale('en'));
  late Future<MeStats> _future = _api.getStats();

  void _reload() => setState(() {
    _future = _api.getStats();
  });

  Future<void> _openDaily() async {
    Sfx.play('paper');
    await Navigator.of(context).push(deskRoute(RoundScreen(apiClient: _api)));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    if (!FirstTime.letterRead) {
      return Desk(
        child: WelcomeLetter(
          onDone: () {
            Sfx.room();
            Sfx.play('paper');
            FirstTime.letterDone();
            setState(() {});
          },
        ),
      );
    }
    return Desk(
      child: FutureBuilder<MeStats>(
        future: _future,
        builder: (context, snapshot) {
          // Keep the old desk while refreshing, so coming back never blinks.
          final stats = snapshot.data;
          if (snapshot.hasError && snapshot.connectionState == ConnectionState.done) {
            return DeskNote.error(context, snapshot.error!, onRetry: _reload);
          }
          if (stats == null) return const DeskWaiting();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              TopBar(locale: _locale, streak: stats.streak),
              const SizedBox(height: 10),
              const _Nameplate(),
              const SizedBox(height: 26),
              DailyFolder(stats: stats, onOpen: _openDaily),
              if (stats.recent.isNotEmpty) ...[
                const SizedBox(height: 30),
                _Logbook(recent: stats.recent),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// The one letter a new player reads. What the game is, and nothing about how:
/// the memo has the rule and the numbers explain themselves.
class WelcomeLetter extends StatelessWidget {
  const WelcomeLetter({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PaperWithButton(
      button: l.letterButton,
      onPressed: onDone,
      child: PaperSheet(
        seed: 77,
        color: Moat.card,
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.letterTitle, style: Moat.serif(28, weight: 600, height: 1.1)),
            const SizedBox(height: 14),
            Text(l.letterBody1, style: Moat.serif(19, height: 1.4)),
            const SizedBox(height: 12),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l.letterCompany, style: Moat.serif(19)),
                const SizedBox(width: 8),
                const Redacted(width: 150, height: 21),
              ],
            ),
            const SizedBox(height: 12),
            Text(l.letterBody2, style: Moat.serif(19, height: 1.4)),
          ],
        ),
      ),
    );
  }
}

/// Screens lie on the same desk, so moving between them is a quick fade and
/// not a page sliding over another page.
Route<T> deskRoute<T>(Widget page) => PageRouteBuilder<T>(
  pageBuilder: (_, _, _) => page,
  transitionDuration: const Duration(milliseconds: 180),
  reverseTransitionDuration: const Duration(milliseconds: 140),
  transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
);

class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.locale, required this.streak});

  final LocaleController locale;
  final int streak;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Row(
      children: [
        if (streak > 0) StreakCalendar(days: streak),
        const Spacer(),
        ValueListenableBuilder<bool>(
          valueListenable: Sfx.on,
          builder: (context, on, _) => IconButton(
            tooltip: on ? l.soundOff : l.soundOn,
            onPressed: Sfx.toggle,
            color: Moat.paper,
            icon: Icon(on ? Icons.volume_up_outlined : Icons.volume_off_outlined, size: 22),
          ),
        ),
        ListenableBuilder(
          listenable: locale,
          builder: (context, _) {
            final next = locale.value.languageCode == 'en'
                ? const Locale('nb')
                : const Locale('en');
            return Tooltip(
              message: l.languageMenuTooltip,
              child: QuietLink(
                label: next.languageCode == 'nb' ? 'Norsk' : 'English',
                onTap: () => locale.setLocale(next),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// A tear-off calendar: the day count is the streak.
class StreakCalendar extends StatelessWidget {
  const StreakCalendar({super.key, required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Semantics(
      label: l.streakDays(days),
      excludeSemantics: true,
      child: Container(
        decoration: const BoxDecoration(
          color: Moat.card,
          boxShadow: [BoxShadow(color: Moat.shadow, offset: Offset(2, 3))],
        ),
        child: Column(
          children: [
            Container(
              color: Moat.oxblood,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: Text(l.homeStreakLabel, style: Moat.mono(11, bold: true, color: Moat.card)),
            ),
            Text('$days', style: Moat.mono(20, bold: true, height: 1.3)),
          ],
        ),
      ),
    );
  }
}

class _Nameplate extends StatelessWidget {
  const _Nameplate();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Center(
      child: Container(
        padding: const EdgeInsets.fromLTRB(26, 12, 26, 12),
        decoration: BoxDecoration(
          color: Moat.brass,
          border: Border.all(color: const Color(0xFF8C6A22), width: 2),
          boxShadow: const [BoxShadow(color: Moat.shadow, offset: Offset(3, 5))],
        ),
        child: Column(
          children: [
            Text(l.appTitle, style: Moat.mono(34, bold: true, spacing: 2, height: 1.1)),
            Text('My Own Analysis Triumphs', style: Moat.serif(16, italic: true)),
          ],
        ),
      ),
    );
  }
}

/// Today's case as a manila folder. Played: it carries the result.
class DailyFolder extends StatelessWidget {
  const DailyFolder({super.key, required this.stats, required this.onOpen});

  final MeStats stats;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = AppNumberFormat(Localizations.localeOf(context).toString());
    final played = stats.dailyPlayedToday;
    return Folder(
      tab: l.homeTodayLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.homeDailyRoundTitle, style: Moat.serif(28, weight: 600, height: 1.1)),
          const SizedBox(height: 6),
          Text(
            played
                ? l.homePlayedTodayMessage(f.signedDecimal(stats.todayScore ?? 0))
                : l.homeNotPlayedMessage,
            style: Moat.serif(18, height: 1.32),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: CardButton(
              label: played ? l.homeSeeResultButton : l.homePlayButton,
              primary: !played,
              onPressed: onOpen,
            ),
          ),
        ],
      ),
    );
  }
}

/// A manila folder with a tab sticking up.
class Folder extends StatelessWidget {
  const Folder({super.key, required this.tab, required this.child, this.seed = 21});

  final String tab;
  final Widget child;
  final int seed;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        margin: const EdgeInsets.only(left: 14),
        padding: const EdgeInsets.fromLTRB(16, 5, 16, 3),
        decoration: const BoxDecoration(
          color: Moat.folder,
          borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
        ),
        child: Text(tab, style: Moat.mono(13, bold: true)),
      ),
      PaperSheet(color: Moat.folder, tilt: false, seed: seed, child: child),
    ],
  );
}

class _Logbook extends StatelessWidget {
  const _Logbook({required this.recent});

  final List<SessionSummary> recent;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = AppNumberFormat(Localizations.localeOf(context).toString());
    return PaperSheet(
      ruled: true,
      seed: 8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.homeRecentRoundsTitle, style: Moat.serif(20, weight: 600)),
          const SizedBox(height: 6),
          for (final s in recent.take(5))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      s.dailyDate ?? l.homeRoundNumber(s.sessionId),
                      style: Moat.serif(17),
                    ),
                  ),
                  Text(
                    s.score == null ? l.dashPlaceholder : f.signedDecimal(s.score!),
                    style: Moat.mono(17, bold: true, color: Moat.outcome(s.score ?? 0)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
