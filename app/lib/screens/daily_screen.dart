import 'package:flutter/material.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';

import '../l10n/app_localizations.dart';
import '../l10n/error_messages.dart';
import '../models/choice.dart';
import '../models/daily_batch.dart';
import '../models/decision.dart';
import '../models/reveal.dart';
import '../services/api_client.dart';
import '../widgets/game_card_view.dart';
import 'reveal_screen.dart';

/// Dagens runde — the full loop, end to end (06 §7).
///
/// Loads the daily batch and lets you choose per card: swipe left = Short,
/// right = Long, and Cash via the button (vertical is reserved for scrolling
/// the card). After the fifth choice the round auto-submits and the reveal
/// takes over the screen (playing → submitting → reveal).
///
/// CP 4.2 states (05 §4.1/§4.3, 06 §5):
/// * `/v1/daily` 404 → «Ingen runde i dag» empty state, not an error.
/// * `already_played: true` + reveal → straight to the stored reveal.
/// * submit `409 DAILY_ALREADY_PLAYED` → the stored reveal (from the 409 body
///   or by re-fetching `/v1/daily`), never a second attempt.
///
/// `lang` (docs/i18n.md): the API call carries the player's current UI
/// language. [didChangeDependencies] keeps [ApiClient.lang] in sync with
/// [Localizations.localeOf] and re-fetches the batch if the language changed
/// while this screen was already on screen.
class DailyScreen extends StatefulWidget {
  const DailyScreen({super.key, this.apiClient});

  /// Injectable so tests can supply a fake batch without networking.
  final ApiClient? apiClient;

  @override
  State<DailyScreen> createState() => _DailyScreenState();
}

class _DailyScreenState extends State<DailyScreen> {
  late final ApiClient _api = widget.apiClient ?? ApiClient();
  final CardSwiperController _controller = CardSwiperController();

  late Future<DailyBatch> _future = _api.getDaily();
  final Map<int, Choice> _choices = {}; // card_no -> choice
  final Map<int, int> _responseMs = {}; // card_no -> ms shown-to-choice
  final Stopwatch _cardTimer = Stopwatch();
  int _swiped = 0;
  bool _done = false;
  Choice? _pendingChoice; // set by the Cash button so its swipe records Cash
  Reveal? _reveal;
  Object? _submitError;
  String? _lang; // last language sent to the API, to detect a change

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Localizations.localeOf(context).languageCode;
    _api.lang = lang;
    if (_lang != null && _lang != lang) {
      _reload();
    }
    _lang = lang;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _choices.clear();
      _responseMs.clear();
      _cardTimer
        ..stop()
        ..reset();
      _swiped = 0;
      _done = false;
      _reveal = null;
      _submitError = null;
      _future = _api.getDaily();
    });
  }

  Future<void> _submit(DailyBatch batch) async {
    setState(() => _submitError = null);
    try {
      final decisions = [
        for (final card in batch.cards)
          Decision(
            cardNo: card.cardNo,
            choice: _choices[card.cardNo]!,
            responseMs: _responseMs[card.cardNo],
          ),
      ];
      final reveal = await _api.submitBatch(batch.batchId, decisions);
      if (mounted) setState(() => _reveal = reveal);
    } on AlreadyPlayedException catch (e) {
      // One attempt per daily (05 §4.3). Not an error for the player: show
      // the stored result. If the 409 body carried none, `/v1/daily` returns
      // the already_played branch with the reveal, so re-fetch.
      if (!mounted) return;
      if (e.reveal != null) {
        setState(() => _reveal = e.reveal);
      } else {
        _reload();
      }
    } catch (error) {
      if (mounted) setState(() => _submitError = error);
    }
  }

  void _close() {
    final nav = Navigator.of(context);
    if (nav.canPop()) nav.pop();
  }

  Choice? _choiceFor(CardSwiperDirection direction) => switch (direction) {
    CardSwiperDirection.right => Choice.long,
    CardSwiperDirection.left => Choice.short,
    CardSwiperDirection.top => Choice.cash,
    _ => null,
  };

  bool _onSwipe(DailyBatch batch, int previousIndex, CardSwiperDirection dir) {
    final choice = _pendingChoice ?? _choiceFor(dir);
    _pendingChoice = null;
    if (choice == null) return false; // ignore directions we don't use
    setState(() {
      final cardNo = batch.cards[previousIndex].cardNo;
      _choices[cardNo] = choice;
      _responseMs[cardNo] = _cardTimer.elapsedMilliseconds;
      _cardTimer.reset();
      _swiped = previousIndex + 1;
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.homeDailyRoundTitle)),
      body: SafeArea(
        child: FutureBuilder<DailyBatch>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              final error = snapshot.error!;
              if (error is NoDailyRoundException) {
                return _EmptyView(onRetry: _reload);
              }
              return _ErrorView(error: error, onRetry: _reload);
            }
            return _buildBatch(snapshot.data!);
          },
        ),
      ),
    );
  }

  Widget _buildBatch(DailyBatch batch) {
    final l10n = AppLocalizations.of(context);
    if (batch.alreadyPlayed) {
      // 05 §4.1: already submitted today -> the result instead of the cards.
      // 06 §7: alreadyPlayed short-circuits to reveal.
      final reveal = batch.reveal;
      if (reveal != null) return RevealView(reveal: reveal, onClose: _close);
      return _EmptyView(
        title: l10n.dailyAlreadyPlayedTitle,
        message: l10n.dailyAlreadyPlayedMessage,
        onRetry: _reload,
      );
    }
    if (batch.cards.isEmpty) return _EmptyView(onRetry: _reload);
    if (_done) return _buildAfterPlay(batch);

    if (!_cardTimer.isRunning) _cardTimer.start(); // first card is on screen

    final total = batch.cards.length;
    return Column(
      children: [
        // Batch-level framing only. The macro regime lives on each card's
        // strip (04 §5.6), so it is deliberately NOT repeated here.
        _IntroBanner(intro: batch.intro),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              l10n.dailyCardCounter(_swiped + 1, total),
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ),
        Expanded(
          child: CardSwiper(
            controller: _controller,
            cardsCount: total,
            numberOfCardsDisplayed: total >= 2 ? 2 : 1,
            isLoop: false,
            allowedSwipeDirection: const AllowedSwipeDirection.only(
              left: true,
              right: true,
            ),
            padding: const EdgeInsets.all(16),
            onSwipe: (previousIndex, currentIndex, direction) =>
                _onSwipe(batch, previousIndex, direction),
            onEnd: () {
              setState(() => _done = true);
              _submit(batch);
            },
            // Only the top card shows content; the card peeking out behind is
            // face-down like a deck, so text never bleeds through the edges.
            cardBuilder: (context, index, _, _) => index == _swiped
                ? GameCardView(card: batch.cards[index])
                : const _DeckBack(),
          ),
        ),
        _ChoiceBar(
          onShort: () => _controller.swipe(CardSwiperDirection.left),
          onCash: () {
            _pendingChoice = Choice.cash;
            _controller.swipe(CardSwiperDirection.right);
          },
          onLong: () => _controller.swipe(CardSwiperDirection.right),
        ),
      ],
    );
  }

  /// submitting → reveal (06 §7); a failed submit gets a retry that re-sends
  /// the same choices (idempotent per 05 §4.3).
  Widget _buildAfterPlay(DailyBatch batch) {
    final reveal = _reveal;
    if (reveal != null) {
      // Daily is one attempt (05 §4.1): no replay. Practice may replay.
      return batch.isDaily
          ? RevealView(reveal: reveal, onClose: _close)
          : RevealView(reveal: reveal, onReplay: _reload);
    }
    if (_submitError != null) {
      return _ErrorView(error: _submitError!, onRetry: () => _submit(batch));
    }
    return const Center(child: CircularProgressIndicator());
  }
}

/// Underweight / Cash / Long action row (the `short` choice is shown as
/// «Underweight»: it pays when the stock lags the index, docs/reveal.md §5). Neutral styling — colour is reserved for the
/// reveal (06 §1/§14), so nothing here implies an outcome during blind play.
class _ChoiceBar extends StatelessWidget {
  const _ChoiceBar({
    required this.onShort,
    required this.onCash,
    required this.onLong,
  });

  final VoidCallback onShort;
  final VoidCallback onCash;
  final VoidCallback onLong;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onShort,
              icon: const Icon(Icons.arrow_back),
              label: FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.dailyShortButton, maxLines: 1)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              onPressed: onCash,
              icon: const Icon(Icons.arrow_upward),
              label: FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.dailyCashButton, maxLines: 1)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onLong,
              icon: const Icon(Icons.arrow_forward),
              label: FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.dailyLongButton, maxLines: 1)),
            ),
          ),
        ],
      ),
    );
  }
}

/// The face-down back of the next card in the stack. Deliberately empty of
/// information — its only job is depth without content bleed.
class _DeckBack extends StatelessWidget {
  const _DeckBack();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Card(
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      child: Container(
        width: double.infinity,
        alignment: Alignment.center,
        child: Text(
          l10n.appTitle,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: 4,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
          ),
        ),
      ),
    );
  }
}

/// Strips trailing `.`/`!`/`?` from [sentence] so composing it with a second
/// sentence never doubles the punctuation. The API's `intro.market_sentiment`
/// already ends with its own full stop (e.g. "...kjøpsmuligheter."), and the
/// banner used to append another one unconditionally, producing "..".
@visibleForTesting
String stripTrailingSentencePunctuation(String sentence) =>
    sentence.trim().replaceAll(RegExp(r'[.!?]+$'), '');

/// Compact batch framing shown before card 1: market sentiment + the one-line
/// scene-set. The macro regime (rate/inflation/GDP) is intentionally absent —
/// it lives on every card's macro strip, so repeating it here just wasted
/// space (user feedback 2026-07-13).
class _IntroBanner extends StatelessWidget {
  const _IntroBanner({required this.intro});

  final Intro intro;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final onColor = theme.colorScheme.onPrimaryContainer;
    final sentiment = stripTrailingSentencePunctuation(intro.marketSentiment);
    final note = intro.note.trim();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.insights_outlined, size: 18, color: onColor),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: theme.textTheme.bodySmall?.copyWith(
                  color: onColor,
                  height: 1.35,
                ),
                children: [
                  TextSpan(
                    text: sentiment.isEmpty
                        ? '${l10n.dailyIntroMarketLabel}: '
                        : '${l10n.dailyIntroMarketLabel}: $sentiment. ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: note),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// No live daily round (`/v1/daily` 404 «Ingen aktiv daglig runde») — an
/// expected state with calm copy, not a failure.
class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.onRetry, this.title, this.message});

  final VoidCallback onRetry;
  final String? title;
  final String? message;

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
            Icon(
              Icons.hourglass_empty,
              size: 40,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(title ?? l10n.dailyEmptyTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              message ?? l10n.errorNoDaily,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: onRetry,
              child: Text(l10n.dailyCheckAgainButton),
            ),
          ],
        ),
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
