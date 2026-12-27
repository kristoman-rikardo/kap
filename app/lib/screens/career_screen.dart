import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../models/career.dart';
import '../services/api_client.dart';
import '../services/sfx.dart';
import '../theme/moat.dart';
import '../widgets/desk.dart';
import '../widgets/office.dart';
import '../widgets/stamp.dart';
import 'round_screen.dart';

String moneyText(int amount) => '\$${NumberFormat('#,##0', 'en').format(amount)}';

String roomName(AppLocalizations l, int level) => switch (level) {
  1 => l.room1,
  2 => l.room2,
  3 => l.room3,
  4 => l.room4,
  _ => l.room5,
};

(String, String) itemText(AppLocalizations l, String key) => switch (key) {
  'lamp' => (l.itemLamp, l.itemLampText),
  'plant' => (l.itemPlant, l.itemPlantText),
  'textbook' => (l.itemTextbook, l.itemTextbookText),
  'rug' => (l.itemRug, l.itemRugText),
  'clock' => (l.itemClock, l.itemClockText),
  'fax' => (l.itemFax, l.itemFaxText),
  'bookshelf' => (l.itemBookshelf, l.itemBookshelfText),
  'armchair' => (l.itemArmchair, l.itemArmchairText),
  'terminal' => (l.itemTerminal, l.itemTerminalText),
  'painting' => (l.itemPainting, l.itemPaintingText),
  'globe' => (l.itemGlobe, l.itemGlobeText),
  'train' => (l.itemTrain, l.itemTrainText),
  _ => (key, ''),
};

/// The mail-order catalogue. Buying shows the thing landing in the room, so
/// the room stays on top of the page.
class CatalogueScreen extends StatefulWidget {
  const CatalogueScreen({super.key, required this.api, required this.career});

  final ApiClient api;
  final Career career;

  @override
  State<CatalogueScreen> createState() => _CatalogueScreenState();
}

class _CatalogueScreenState extends State<CatalogueScreen> {
  late Career _career = widget.career;
  String? _arriving;
  String? _buying;
  bool _failed = false;

  Future<void> _buy(ShopItem item) async {
    if (_buying != null) return;
    setState(() {
      _buying = item.key;
      _failed = false;
    });
    try {
      final career = await widget.api.buy(item.key);
      if (!mounted) return;
      Sfx.play('coin');
      Future.delayed(const Duration(milliseconds: 320), () {
        Sfx.play('drop');
        Sfx.thump();
      });
      setState(() {
        _career = career;
        _arriving = item.key;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _buying = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Desk(
      child: Column(
        children: [
          SizedBox(
            height: 220,
            child: OfficeView(
              level: _career.level,
              owned: _career.owned,
              certificates: _career.certificates.length,
              arriving: _arriving,
              semanticLabel: roomName(l, _career.level),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l.catalogueTitle,
                    style: Moat.serif(24, weight: 600, color: Moat.paper),
                  ),
                ),
                Text(moneyText(_career.money), style: Moat.mono(20, bold: true, color: Moat.paper)),
              ],
            ),
          ),
          if (_failed) Text(l.buyFailed, style: Moat.serif(16, italic: true, color: Moat.paper)),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
              children: [
                for (final item in _career.shop)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _CatalogueRow(
                      item: item,
                      career: _career,
                      busy: _buying == item.key,
                      onBuy: () => _buy(item),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12, top: 14),
            child: CardButton(label: l.verdictDone, onPressed: () => Navigator.of(context).pop()),
          ),
        ],
      ),
    );
  }
}

class _CatalogueRow extends StatelessWidget {
  const _CatalogueRow({
    required this.item,
    required this.career,
    required this.busy,
    required this.onBuy,
  });

  final ShopItem item;
  final Career career;
  final bool busy;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (name, text) = itemText(l, item.key);
    final locked = item.minLevel > career.level;
    final affordable = item.price <= career.money;
    return PaperSheet(
      color: Moat.card,
      tilt: false,
      seed: item.price,
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
      child: Row(
        children: [
          ItemPicture(item: item.key, faded: locked),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: Moat.serif(18, weight: 600, height: 1.15)),
                Text(
                  text,
                  style: Moat.serif(
                    15.5,
                    height: 1.2,
                    color: item.tool ? Moat.forest : Moat.inkSoft,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (item.owned)
            StampMark(text: l.owned, color: Moat.oxblood, size: 13, seed: item.price, angle: -0.1)
          else if (locked)
            Text(
              l.needsLevel(item.minLevel),
              style: Moat.serif(16, italic: true, color: Moat.inkSoft),
            )
          else
            CardButton(
              label: moneyText(item.price),
              compact: true,
              primary: affordable,
              onPressed: affordable && !busy ? onBuy : null,
            ),
        ],
      ),
    );
  }
}

/// Shown once when a level opens: the new room, and what is new about it.
class MovedUpScreen extends StatefulWidget {
  const MovedUpScreen({super.key, required this.career});

  final Career career;

  @override
  State<MovedUpScreen> createState() => _MovedUpScreenState();
}

class _MovedUpScreenState extends State<MovedUpScreen> with SingleTickerProviderStateMixin {
  /// The room is set down with a thud, then the letter slides in under it.
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  Timer? _thud;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (calmMotion(context)) {
        _c.value = 1;
        return;
      }
      _c.forward();
      _thud = Timer(_c.duration! * 0.36, () {
        Sfx.play('moat');
        Sfx.thump();
      });
    });
  }

  @override
  void dispose() {
    _thud?.cancel();
    _c.dispose();
    super.dispose();
  }

  Widget _moved(double from, double to, Offset start, Widget child) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) {
      final t = Curves.easeInCubic.transform(((_c.value - from) / (to - from)).clamp(0, 1));
      // A short shake when the room lands.
      final shake = _c.value > 0.36 && _c.value < 0.46 ? math.sin(_c.value * 260) * 2 : 0.0;
      return Transform.translate(offset: start * (1 - t) + Offset(0, shake), child: child);
    },
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = widget.career;
    return Desk(
      child: PaperWithButton(
        button: l.movedUpButton,
        onPressed: () => Navigator.of(context).pop(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _moved(
              0.05,
              0.36,
              const Offset(0, -640),
              AspectRatio(
                aspectRatio: 1.17,
                child: OfficeView(
                  level: c.level,
                  owned: c.owned,
                  certificates: c.certificates.length,
                  semanticLabel: roomName(l, c.level),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _moved(
              0.6,
              0.85,
              const Offset(520, 0),
              PaperSheet(
                color: Moat.card,
                seed: c.level + 60,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l.movedUpTitle, style: Moat.mono(13, bold: true, color: Moat.inkSoft)),
                    const SizedBox(height: 4),
                    Text(roomName(l, c.level), style: Moat.serif(28, weight: 600, height: 1.1)),
                    const SizedBox(height: 8),
                    Text(switch (c.level) {
                      2 => l.movedUp2,
                      3 => l.movedUp3,
                      4 => l.movedUp4,
                      _ => l.movedUp5,
                    }, style: Moat.serif(18, height: 1.35)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
