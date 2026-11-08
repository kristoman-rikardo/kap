import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/error_messages.dart';
import '../l10n/number_format.dart';
import '../models/me_stats.dart';
import '../services/api_client.dart';
import '../services/locale_controller.dart';
import 'daily_screen.dart';

/// Hjem — appens rot. Gjør tilstand synlig: har du spilt i dag, streaken din,
/// og historikken lest fra databasen (05 §4.5). Dagens runde pushes herfra,
/// og stats lastes på nytt når du kommer tilbake — så en spilt runde skal
/// umiddelbart synes her. Det er persistensbeviset.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.apiClient, this.localeController});

  /// Injectable so tests can supply fake stats without networking.
  final ApiClient? apiClient;

  /// Injectable so tests can drive the language toggle without touching
  /// shared_preferences. Falls back to an unpersisted English controller.
  final LocaleController? localeController;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final ApiClient _api = widget.apiClient ?? ApiClient();
  late final LocaleController _locale =
      widget.localeController ?? LocaleController(const Locale('en'));
  late Future<MeStats> _future = _api.getStats();

  void _reload() {
    // Block body on purpose: an arrow `() => _future = _api.getStats()` returns
    // the assigned Future, which trips setState's "callback returned a Future"
    // assert and skips markNeedsBuild in debug — the screen never repaints.
    setState(() {
      _future = _api.getStats();
    });
  }

  Future<void> _playDaily() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => DailyScreen(apiClient: _api)));
    _reload(); // tilbake fra runden -> hent fersk tilstand fra API-et
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        centerTitle: true,
        actions: [_LanguageMenuButton(controller: _locale)],
      ),
      body: SafeArea(
        child: FutureBuilder<MeStats>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _ErrorView(error: snapshot.error!, onRetry: _reload);
            }
            return _buildStats(snapshot.data!);
          },
        ),
      ),
    );
  }

  Widget _buildStats(MeStats stats) {
    final l10n = AppLocalizations.of(context);
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _StatsStrip(stats: stats),
          const SizedBox(height: 16),
          _DailyCard(stats: stats, onPlay: _playDaily),
          const SizedBox(height: 24),
          if (stats.recent.isNotEmpty) ...[
            Text(
              l10n.homeRecentRoundsTitle,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final session in stats.recent) _SessionTile(session: session),
          ],
        ],
      ),
    );
  }
}

String _signedScore(BuildContext context, double v) =>
    AppNumberFormat(Localizations.localeOf(context).toString())
        .signedDecimal(v);

/// Small language picker — the only place the player switches between
/// English and Norwegian (docs/i18n.md). Language names are shown in their
/// own language regardless of which one is active, by convention.
class _LanguageMenuButton extends StatelessWidget {
  const _LanguageMenuButton({required this.controller});

  final LocaleController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => PopupMenuButton<Locale>(
        tooltip: l10n.languageMenuTooltip,
        icon: const Icon(Icons.translate),
        onSelected: controller.setLocale,
        itemBuilder: (context) => [
          CheckedPopupMenuItem(
            value: const Locale('en'),
            checked: controller.value.languageCode == 'en',
            child: Text(l10n.languageEnglish),
          ),
          CheckedPopupMenuItem(
            value: const Locale('nb'),
            checked: controller.value.languageCode == 'nb',
            child: Text(l10n.languageNorwegian),
          ),
        ],
      ),
    );
  }
}

class _StatsStrip extends StatelessWidget {
  const _StatsStrip({required this.stats});

  final MeStats stats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: _StatCell(
            icon: Icons.local_fire_department,
            value: '${stats.streak}',
            label: l10n.homeStreakLabel,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCell(
            icon: Icons.style_outlined,
            value: '${stats.roundsPlayed}',
            label: l10n.homeRoundsPlayedLabel,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCell(
            icon: Icons.sports_esports_outlined,
            value: stats.todayScore == null
                ? l10n.dashPlaceholder
                : _signedScore(context, stats.todayScore!),
            label: l10n.homeTodayLabel,
          ),
        ),
      ],
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dagens runde — to tilstander her: ikke spilt (CTA) og spilt (kvittering).
/// Ett forsøk per dag (05 §4.1): etter spilt runde åpner knappen reveal-en
/// igjen (`/v1/daily` svarer `already_played` + lagret resultat). «Ingen aktiv
/// runde» oppdages først av `/v1/daily` (404) og vises i DailyScreen.
class _DailyCard extends StatelessWidget {
  const _DailyCard({required this.stats, required this.onPlay});

  final MeStats stats;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final played = stats.dailyPlayedToday;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.homeDailyRoundTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            played
                ? l10n.homePlayedTodayMessage(
                    _signedScore(context, stats.todayScore ?? 0),
                  )
                : l10n.homeNotPlayedMessage,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 14),
          if (played)
            OutlinedButton(
              onPressed: onPlay,
              child: Text(l10n.homeSeeResultButton),
            )
          else
            FilledButton(
              onPressed: onPlay,
              child: Text(l10n.homePlayButton),
            ),
        ],
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session});

  final SessionSummary session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final format = AppNumberFormat(Localizations.localeOf(context).toString());
    final score = session.score;
    final hitRate = session.hitRate;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              session.dailyDate ?? l10n.homeRoundNumber(session.sessionId),
              style: theme.textTheme.bodyMedium,
            ),
          ),
          if (hitRate != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                l10n.homeHitRate(format.percent(hitRate)),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          Text(
            score == null
                ? l10n.dashPlaceholder
                : l10n.homeScorePointsShort(format.signedDecimal(score)),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.errorTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              localizedErrorMessage(l10n, error),
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onRetry,
              child: Text(l10n.errorRetryButton),
            ),
          ],
        ),
      ),
    );
  }
}
