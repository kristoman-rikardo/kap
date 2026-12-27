import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../l10n/number_format.dart';
import '../models/career.dart';
import '../models/choice.dart';
import '../models/me_stats.dart';
import '../services/api_client.dart';
import '../services/first_time.dart';
import '../services/locale_controller.dart';
import '../services/sfx.dart';
import '../theme/moat.dart';
import '../widgets/desk.dart';
import '../widgets/redaction.dart';
import '../widgets/office.dart';
import 'career_screen.dart';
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
  late Future<(MeStats, Career)> _future = _load();
  final ScrollController _scroll = ScrollController();
  int? _knownLevel;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<(MeStats, Career)> _load() async {
    final (stats, career) = await (_api.getStats(), _api.getCareer()).wait;
    return (stats, career);
  }

  void _reload() => setState(() {
    _future = _load();
  });

  /// Opens a screen on the desk, and shows the new room when a round in it
  /// opened the next level.
  Future<void> _open(Widget screen) async {
    Sfx.play('paper');
    await Navigator.of(context).push(deskRoute<void>(screen));
    if (!mounted) return;
    final before = _knownLevel;
    _reload();
    try {
      final (_, career) = await _future;
      if (mounted && before != null && career.level > before) {
        // Come back to the new room, not to wherever the list was.
        if (_scroll.hasClients) _scroll.jumpTo(0);
        await Navigator.of(context).push(deskRoute<void>(MovedUpScreen(career: career)));
      }
    } catch (_) {
      // The desk shows the error itself.
    }
  }

  void _openDaily(Career career) {
    final tools = career.shop.any((i) => i.tool && i.owned);
    _open(
      RoundScreen(
        apiClient: _api,
        memoNote: tools ? AppLocalizations.of(context).dailyNoTools : null,
      ),
    );
  }

  void _openOld(SessionSummary s) =>
      _open(RoundScreen(apiClient: _api, load: (api) => api.getResult(s.batchId!)));

  void _openLevel(int level) => _open(
    RoundScreen(
      apiClient: _api,
      load: (api) => api.getLevelRound(level),
      title: roomName(AppLocalizations.of(context), level),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!FirstTime.letterRead) {
      return Desk(
        ring: true,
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
      child: FutureBuilder<(MeStats, Career)>(
        future: _future,
        builder: (context, snapshot) {
          // Keep the old desk while refreshing, so coming back never blinks.
          final data = snapshot.data;
          if (snapshot.hasError && snapshot.connectionState == ConnectionState.done) {
            return DeskNote.error(context, snapshot.error!, onRetry: _reload);
          }
          if (data == null) return const DeskWaiting();
          final (stats, career) = data;
          _knownLevel = career.level;
          final l = AppLocalizations.of(context);
          final daily = DailyFolder(stats: stats, onOpen: () => _openDaily(career));
          final work = CareerFolder(career: career, onOpen: _openLevel);
          final fresh = stats.roundsPlayed == 0;
          return ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              TopBar(locale: _locale, streak: stats.streak),
              AspectRatio(
                aspectRatio: 1.2,
                child: OfficeView(
                  level: career.level,
                  owned: career.owned,
                  certificates: career.certificates.length,
                  semanticLabel: roomName(l, career.level),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const _Nameplate(),
                  const Spacer(),
                  if (!fresh)
                    CardButton(
                      label: '${moneyText(career.money)}  ${l.catalogueTitle}',
                      primary: false,
                      compact: true,
                      onPressed: () => _open(CatalogueScreen(api: _api, career: career)),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              // Always in this order, so nothing jumps between visits.
              work,
              const SizedBox(height: 22),
              daily,
              if (stats.recent.isNotEmpty) ...[
                const SizedBox(height: 26),
                _Logbook(recent: stats.recent, calls: career.calls, onOpen: _openOld),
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

/// The desk is the same on every screen, so the route itself does nothing:
/// [Desk] slides the papers in over wood that stands still.
Route<T> deskRoute<T>(Widget page) => PageRouteBuilder<T>(
  pageBuilder: (_, _, _) => page,
  transitionDuration: const Duration(milliseconds: 340),
  reverseTransitionDuration: const Duration(milliseconds: 220),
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
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 7, 10, 7),
    decoration: BoxDecoration(
      color: Moat.brass,
      border: Border.all(color: const Color(0xFF8C6A22), width: 2),
      boxShadow: const [BoxShadow(color: Moat.shadow, offset: Offset(2, 4))],
    ),
    child: Text(
      AppLocalizations.of(context).appTitle,
      style: Moat.mono(19, bold: true, spacing: 1, height: 1.1),
    ),
  );
}

/// The career: which room you work from, and the stars that open the next.
class CareerFolder extends StatelessWidget {
  const CareerFolder({super.key, required this.career, required this.onOpen});

  final Career career;
  final void Function(int level) onOpen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final now = career.current;
    final need = now.starsToNext;
    final empty = now.played >= now.rounds;
    // Finished here: earlier drawers may still have cases.
    final open = empty ? career.levels.where((x) => x.open && x.played < x.rounds).lastOrNull : now;
    return Folder(
      tab: l.levelTab(career.level),
      seed: 33,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(roomName(l, career.level), style: Moat.serif(28, weight: 600, height: 1.1)),
          const SizedBox(height: 8),
          if (need != null) ...[
            Semantics(
              label: l.starsProgress(now.stars, need),
              excludeSemantics: true,
              child: Row(
                children: [
                  for (var i = 0; i < need; i++)
                    Icon(
                      i < now.stars ? Icons.star_sharp : Icons.star_border_sharp,
                      size: 24,
                      color: i < now.stars ? Moat.forest : Moat.inkSoft,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(l.starsToGo(need - now.stars), style: Moat.serif(18, height: 1.3)),
          ] else
            Text(l.topLevel, style: Moat.serif(18, height: 1.3)),
          const SizedBox(height: 14),
          if (open == null)
            Text(l.allCasesDone, style: Moat.serif(18, italic: true))
          else
            Align(
              alignment: Alignment.centerLeft,
              child: CardButton(label: l.careerButton, onPressed: () => onOpen(open.level)),
            ),
        ],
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
              primary: false,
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
  const _Logbook({required this.recent, required this.calls, required this.onOpen});

  final List<SessionSummary> recent;
  final List<Calls> calls;
  final void Function(SessionSummary) onOpen;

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
            Semantics(
              container: true,
              button: s.batchId != null,
              onTap: s.batchId == null ? null : () => onOpen(s),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: s.batchId == null ? null : () => onOpen(s),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          (s.dailyDate == null
                                  ? null
                                  : DateFormat.MMMMd(
                                      l.localeName,
                                    ).format(DateTime.parse(s.dailyDate!))) ??
                              (s.level == null ? l.homeOldCase : roomName(l, s.level!)),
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
              ),
            ),
          // A handful of calls says nothing yet.
          if (calls.fold(0, (n, c) => n + c.total) >= 10) ...[
            const SizedBox(height: 12),
            for (final c in calls)
              Text(switch (c.choice) {
                Choice.short => l.recordSell(c.right, c.total),
                _ => l.recordBuy(c.right, c.total),
              }, style: Moat.serif(17, italic: true, height: 1.4)),
          ],
        ],
      ),
    );
  }
}
