import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/code_labels.dart';
import '../l10n/error_messages.dart';
import '../models/career.dart';
import '../models/choice.dart';
import '../models/daily_batch.dart';
import '../models/decision.dart';
import '../models/game_card.dart';
import '../models/reveal.dart';
import '../services/api_client.dart';
import '../services/first_time.dart';
import '../services/sfx.dart';
import '../theme/moat.dart';
import '../widgets/case_file.dart';
import '../widgets/desk.dart';
import '../widgets/office.dart';
import '../widgets/stamp.dart';
import '../widgets/terminal.dart';
import 'reveal_screen.dart';

/// One round at the desk: memo → five files → reveal → verdict.
///
/// States kept from CP 4.2 (05 §4.1/§4.3, 06 §5): no live round is an empty
/// state and not an error; an already played round goes straight to the
/// verdict; a `409 DAILY_ALREADY_PLAYED` on submit shows the stored result.
class RoundScreen extends StatefulWidget {
  const RoundScreen({super.key, this.apiClient, this.load, this.title, this.memoNote});

  /// One extra line at the foot of the memo.
  final String? memoNote;

  /// Injectable so tests can supply a fake batch without networking.
  final ApiClient? apiClient;

  /// Where the round comes from. Defaults to the daily case.
  final Future<DailyBatch> Function(ApiClient api)? load;

  final String? title;

  @override
  State<RoundScreen> createState() => _RoundScreenState();
}

class _RoundScreenState extends State<RoundScreen> {
  late final ApiClient _api = widget.apiClient ?? ApiClient();
  late Future<DailyBatch> _future = _fetch();
  final Map<int, Choice> _choices = {};
  final Map<int, int> _responseMs = {};
  bool _memoRead = false;
  bool _done = false;
  Reveal? _reveal;
  Object? _submitError;
  String? _lang;

  Future<DailyBatch> _fetch() => widget.load?.call(_api) ?? _api.getDaily();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Localizations.localeOf(context).languageCode;
    _api.lang = lang;
    if (_lang != null && _lang != lang) _reload();
    _lang = lang;
  }

  void _reload() {
    setState(() {
      _choices.clear();
      _responseMs.clear();
      _memoRead = false;
      _done = false;
      _reveal = null;
      _submitError = null;
      _future = _fetch();
    });
  }

  Future<void> _submit(DailyBatch batch) async {
    FirstTime.numbersLearned();
    setState(() {
      _done = true;
      _submitError = null;
    });
    try {
      final reveal = await _api.submitBatch(batch.batchId, [
        for (final c in batch.cards)
          Decision(
            cardNo: c.cardNo,
            choice: _choices[c.cardNo]!,
            responseMs: _responseMs[c.cardNo],
          ),
      ]);
      if (mounted) setState(() => _reveal = reveal);
    } on AlreadyPlayedException catch (e) {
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

  @override
  Widget build(BuildContext context) {
    return Desk(
      ring: !_memoRead,
      child: FutureBuilder<DailyBatch>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const DeskWaiting();
          if (snapshot.hasError) {
            final error = snapshot.error!;
            final l = AppLocalizations.of(context);
            if (error is NoDailyRoundException) {
              return DeskNote(
                title: l.dailyEmptyTitle,
                body: l.errorNoDaily,
                action: l.dailyCheckAgainButton,
                onAction: _reload,
                onClose: _close,
              );
            }
            return DeskNote.error(context, error, onRetry: _reload, onClose: _close);
          }
          return _round(snapshot.data!);
        },
      ),
    );
  }

  Widget _round(DailyBatch batch) {
    final l = AppLocalizations.of(context);
    if (batch.alreadyPlayed && batch.reveal != null) {
      return VerdictView(
        reveal: batch.reveal!,
        cards: batch.cards,
        dailyDate: batch.dailyDate,
        onClose: _close,
      );
    }
    if (batch.alreadyPlayed || batch.cards.isEmpty) {
      return DeskNote(
        title: batch.alreadyPlayed ? l.dailyAlreadyPlayedTitle : l.dailyEmptyTitle,
        body: batch.alreadyPlayed ? l.dailyAlreadyPlayedMessage : l.errorNoDaily,
        action: l.dailyCheckAgainButton,
        onAction: _reload,
        onClose: _close,
      );
    }
    if (_reveal != null) {
      return RevealFlow(
        reveal: _reveal!,
        cards: batch.cards,
        dailyDate: batch.dailyDate,
        onClose: _close,
      );
    }
    if (_submitError != null) {
      return DeskNote.error(context, _submitError!, onRetry: () => _submit(batch), onClose: _close);
    }
    if (_done) return const DeskWaiting();
    if (!_memoRead) {
      return _Memo(
        batch: batch,
        title: widget.title ?? l.homeDailyRoundTitle,
        note: widget.memoNote,
        onOpen: () {
          Sfx.room();
          Sfx.play('paper');
          setState(() => _memoRead = true);
        },
        onClose: _close,
      );
    }
    return CaseDesk(
      batch: batch,
      choices: _choices,
      onChoice: (card, choice, ms) {
        _choices[card.cardNo] = choice;
        _responseMs[card.cardNo] = ms;
      },
      onUndo: (card) => _choices.remove(card.cardNo),
      onFinished: () => _submit(batch),
      onClose: _close,
    );
  }
}

/// The market memo before file 1: the mood, the rule, how long you hold.
class _Memo extends StatelessWidget {
  const _Memo({
    required this.batch,
    required this.title,
    this.note,
    required this.onOpen,
    required this.onClose,
  });

  final DailyBatch batch;
  final String title;
  final String? note;
  final VoidCallback onOpen;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final intro = batch.intro;
    // A short phone gets the rule first: the button never waits for a scroll.
    final short = MediaQuery.sizeOf(context).height < 640;
    final market = [
      Text(l.memoTitle, style: Moat.serif(short ? 24 : 30, weight: 600, height: 1.05)),
      const SizedBox(height: 12),
      if (intro.marketSentiment.trim().isNotEmpty)
        Text(intro.marketSentiment, style: Moat.serif(18, height: 1.36)),
      if (intro.ratePicture.trim().isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(intro.ratePicture, style: Moat.serif(18, height: 1.36)),
      ],
    ];
    final rules = [
      Text(l.memoHold(batch.horizonYears), style: Moat.serif(18, weight: 600, height: 1.3)),
      const SizedBox(height: 6),
      for (final (c, text) in [
        (Choice.long, l.ruleBuy),
        (Choice.short, l.ruleSell),
        (Choice.cash, l.ruleCash),
      ])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              SizedBox(
                width: 88,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    child: StampMark(
                      text: choiceLabel(l, c),
                      color: choiceInk(c),
                      size: 16,
                      angle: -0.04,
                    ),
                  ),
                ),
              ),
              Expanded(child: Text(text, style: Moat.serif(17, height: 1.2))),
            ],
          ),
        ),
    ];
    final divider = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Container(height: 1.2, color: Moat.ink),
    );
    return PaperWithButton(
      button: l.memoOpenButton,
      onPressed: onOpen,
      onLeave: onClose,
      child: PaperSheet(
        seed: batch.batchId,
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Moat.mono(13, bold: true, color: Moat.inkSoft)),
            const SizedBox(height: 10),
            ...short ? [...rules, divider, ...market] : [...market, divider, ...rules],
            if (note != null) ...[
              const SizedBox(height: 10),
              Text(note!, style: Moat.serif(16, italic: true, color: Moat.graphite)),
            ],
          ],
        ),
      ),
    );
  }
}

/// A sheet to read and one thing to do. The button never leaves the screen;
/// a long sheet scrolls behind it.
class PaperWithButton extends StatelessWidget {
  const PaperWithButton({
    super.key,
    required this.child,
    required this.button,
    required this.onPressed,
    this.onLeave,
  });

  final Widget child;
  final String button;
  final VoidCallback onPressed;
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: child,
          ),
        ),
      ),
      CardButton(label: button, onPressed: onPressed),
      if (onLeave != null)
        QuietLink(label: AppLocalizations.of(context).leaveDesk, onTap: onLeave!),
      const SizedBox(height: 14),
    ],
  );
}

/// The five files and the stamp tray.
class CaseDesk extends StatefulWidget {
  const CaseDesk({
    super.key,
    required this.batch,
    required this.choices,
    required this.onChoice,
    required this.onUndo,
    required this.onFinished,
    required this.onClose,
  });

  final DailyBatch batch;
  final Map<int, Choice> choices;
  final void Function(GameCard card, Choice choice, int ms) onChoice;
  final void Function(GameCard card) onUndo;
  final VoidCallback onFinished;
  final VoidCallback onClose;

  @override
  State<CaseDesk> createState() => _CaseDeskState();
}

class _CaseDeskState extends State<CaseDesk> with TickerProviderStateMixin {
  static const _dragToStamp = 96.0;

  /// Stamp down, short hold, file off the desk.
  late final AnimationController _out = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 820),
  );

  /// Next file slides in.
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  )..value = 0;

  final Stopwatch _clock = Stopwatch()..start();
  final ScrollController _fileScroll = ScrollController();
  int _index = 0;
  Choice? _stamped;
  double _drag = 0;

  @override
  void initState() {
    super.initState();
    _in.forward();
  }

  @override
  void dispose() {
    _out.dispose();
    _fileScroll.dispose();
    _in.dispose();
    super.dispose();
  }

  bool get _busy => _stamped != null;

  /// What the player's tools say about the file on the desk.
  CardTools? get _tools {
    final no = widget.batch.cards[_index].cardNo;
    return widget.batch.tools.where((t) => t.cardNo == no).firstOrNull;
  }

  Future<void> _stamp(Choice choice) async {
    if (_busy) return;
    final card = widget.batch.cards[_index];
    widget.onChoice(card, choice, _clock.elapsedMilliseconds);
    Sfx.room();
    if (_fileScroll.hasClients) _fileScroll.jumpTo(0); // the stamp needs its clear spot
    setState(() => _stamped = choice);
    Timer(const Duration(milliseconds: 150), () {
      Sfx.play('stamp');
      Sfx.thump();
    });
    Timer(const Duration(milliseconds: 580), () => Sfx.play('paper', volume: 0.5));
    if (calmMotion(context)) {
      _out.value = 1;
    } else {
      await _out.forward(from: 0).orCancel.catchError((_) {});
    }
    if (!mounted) return;
    if (_index == widget.batch.cards.length - 1) {
      widget.onFinished();
      return;
    }
    setState(() {
      _index++;
      _stamped = null;
      _drag = 0;
      _out.value = 0;
      _clock.reset();
    });
    unawaited(_in.forward(from: 0));
  }

  void _undo() {
    if (_busy || _index == 0) return;
    Sfx.play('paper');
    setState(() {
      _index--;
      _drag = 0;
      _clock.reset();
    });
    widget.onUndo(widget.batch.cards[_index]);
    _in.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cards = widget.batch.cards;
    return Column(
      children: [
        _Tabs(
          total: cards.length,
          index: _index,
          choices: [for (final c in cards) widget.choices[c.cardNo]],
          onClose: widget.onClose,
          onUndo: _index > 0 && !_busy ? _undo : null,
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            child: GestureDetector(
              onHorizontalDragUpdate: _busy ? null : (d) => setState(() => _drag += d.delta.dx),
              onHorizontalDragEnd: _busy
                  ? null
                  : (d) {
                      // A quick flick needs less distance than a slow drag, as long as
                      // it is still going the way the paper went.
                      final v = d.primaryVelocity ?? 0;
                      final flick = v.abs() > 500 && v.sign == _drag.sign && _drag.abs() > 40;
                      if (_drag.abs() > _dragToStamp || flick) {
                        // Read the paper's position now. A fast flick ends before the
                        // next build, so anything captured there is out of date.
                        _stamp(_drag < 0 ? Choice.short : Choice.long);
                      } else {
                        setState(() => _drag = 0);
                      }
                    },
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (_index < cards.length - 1)
                    Positioned.fill(
                      child: PaperSheet(
                        seed: _index * 31 + 90,
                        color: Moat.paperEdge,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  AnimatedBuilder(
                    animation: Listenable.merge([_out, _in]),
                    builder: (context, child) => _place(context, child!),
                    child: SizedBox.expand(
                      child: CaseFile(
                        key: ValueKey(_index),
                        scroll: _fileScroll,
                        card: cards[_index],
                        total: cards.length,
                        marks: {for (final m in _tools?.marks ?? const <Mark>[]) m.metric: m.level},
                        hint: _index == 0 && !FirstTime.knowsNumbers ? l.numberHint : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_tools?.sector != null || _tools?.history != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 12,
            children: [
              if (_tools?.sector != null)
                ToolButton(
                  item: 'fax',
                  label: l.toolFax,
                  onPressed: () => showFax(context, cards[_index].payload, _tools!.sector!),
                ),
              if (_tools?.history != null)
                ToolButton(
                  item: 'terminal',
                  label: l.toolTerminal,
                  onPressed: () => showTerminal(context, _tools!.history!),
                ),
            ],
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
          child: Row(
            children: [
              for (final c in const [Choice.short, Choice.cash, Choice.long])
                Expanded(
                  child: StampTool(
                    choice: c,
                    label: choiceLabel(l, c),
                    inUse: _stamped == c && !calmMotion(context),
                    onPressed: _busy ? null : () => _stamp(c),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _place(BuildContext context, Widget file) {
    final size = MediaQuery.sizeOf(context);
    final enter = calmMotion(context) ? 1.0 : Curves.easeOutBack.transform(_in.value);
    final t = _out.value;
    final down = Curves.easeIn.transform((t / 0.18).clamp(0, 1));
    final lift = Curves.easeOut.transform(((t - 0.3) / 0.25).clamp(0, 1));
    final away = Curves.easeInCubic.transform(((t - 0.62) / 0.38).clamp(0, 1));
    final shake = t > 0.18 && t < 0.3 ? math.sin(t * 160) * 2 : 0.0;
    final dir = switch (_stamped) {
      Choice.long => 1.0,
      Choice.short => -1.0,
      _ => 0.0,
    };
    final offset = Offset(
      _drag + dir * away * size.width * 1.15,
      (1 - enter) * -size.height * 0.8 +
          (_stamped == Choice.cash ? -away * size.height : 0) +
          shake,
    );
    final showing =
        _stamped ?? (_drag.abs() > 24 ? (_drag < 0 ? Choice.short : Choice.long) : null);
    final ghost = _stamped == null
        ? ((_drag.abs() - 24) / _dragToStamp).clamp(0.0, 0.6)
        : (t >= 0.18 ? 1.0 : 0.0);
    final l = AppLocalizations.of(context);
    // Tall paper has a blank foot. On a short one the title row is the clear spot.
    final tall = size.height >= 760;
    return Transform.translate(
      offset: offset,
      child: Transform.rotate(
        angle: (_drag / 2400) + dir * away * 0.16,
        child: Stack(
          fit: StackFit.expand,
          children: [
            file,
            if (showing != null)
              IgnorePointer(
                child: Align(
                  alignment: tall ? const Alignment(0.35, 0.84) : const Alignment(0.82, -0.76),
                  child: Opacity(
                    opacity: ghost.toDouble(),
                    child: StampMark(
                      text: choiceLabel(l, showing),
                      color: choiceInk(showing),
                      size: tall ? 46 : 34,
                      seed: _index + 3,
                    ),
                  ),
                ),
              ),
            if (_stamped != null && lift < 1 && t > 0)
              IgnorePointer(
                child: Align(
                  alignment: tall ? const Alignment(0.35, 0.86) : const Alignment(0.86, -0.86),
                  child: Transform.translate(
                    offset: Offset(
                      40 * lift,
                      tall ? (1 - down) * 150 - 110 * lift : (1 - down) * 320 - 150 * lift,
                    ),
                    child: Transform.scale(
                      scale: 1.5 - 0.45 * down + 0.4 * lift,
                      child: Opacity(
                        opacity: 1 - lift,
                        child: StampInHand(choice: _stamped!, label: choiceLabel(l, _stamped!)),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Folder tabs: where you are, and a dot of ink on the files already stamped.
class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.total,
    required this.index,
    required this.choices,
    required this.onClose,
    required this.onUndo,
  });

  final int total;
  final int index;
  final List<Choice?> choices;
  final VoidCallback onClose;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SizedBox(
      height: 46,
      child: Row(
        children: [
          _Corner(label: l.leaveDesk, icon: Icons.close, onTap: onClose),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < total; i++)
                  Container(
                    width: 38,
                    height: i == index ? 30 : 23,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == index ? Moat.folder : Moat.folderDark,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                    ),
                    child: i < index && choices[i] != null
                        ? Container(width: 14, height: 5, color: choiceInk(choices[i]!))
                        : Text('${i + 1}', style: Moat.mono(13, bold: true)),
                  ),
              ],
            ),
          ),
          _Corner(label: l.undoButton, icon: Icons.undo, onTap: onUndo),
        ],
      ),
    );
  }
}

class _Corner extends StatelessWidget {
  const _Corner({required this.label, required this.icon, required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onTap,
    icon: Icon(icon, size: 22),
    color: Moat.paper,
    disabledColor: Colors.transparent,
  );
}

/// Waiting is a clean desk with one line on it.
class DeskWaiting extends StatelessWidget {
  const DeskWaiting({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      AppLocalizations.of(context).waiting,
      style: Moat.serif(20, color: Moat.paper, italic: true),
    ),
  );
}

/// A note on the desk: empty states and errors, with one thing to do.
class DeskNote extends StatelessWidget {
  const DeskNote({
    super.key,
    required this.title,
    required this.body,
    required this.action,
    required this.onAction,
    this.onClose,
  });

  factory DeskNote.error(
    BuildContext context,
    Object error, {
    required VoidCallback onRetry,
    VoidCallback? onClose,
  }) {
    final l = AppLocalizations.of(context);
    return DeskNote(
      title: l.errorTitle,
      body: localizedErrorMessage(l, error),
      action: l.errorRetryButton,
      onAction: onRetry,
      onClose: onClose,
    );
  }

  final String title;
  final String body;
  final String action;
  final VoidCallback onAction;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PaperSheet(
            seed: title.length,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: Moat.serif(24, weight: 600)),
                const SizedBox(height: 8),
                Text(body, style: Moat.serif(18)),
              ],
            ),
          ),
          const SizedBox(height: 22),
          CardButton(label: action, onPressed: onAction),
          if (onClose != null)
            QuietLink(label: AppLocalizations.of(context).leaveDesk, onTap: onClose!),
        ],
      ),
    ),
  );
}
