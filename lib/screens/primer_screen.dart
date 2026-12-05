// Musher's Primer (GDD §4.6): cards with a live 4×4 mini-floe each.
import 'package:flutter/material.dart';

import '../app.dart';
import '../data/routes.dart';
import '../side/mini_floe.dart';
import '../state/progress.dart';
import '../state/settings.dart';
import '../ui/tokens.dart';
import '../ui/widgets/buttons.dart';
import '../ui/widgets/paper.dart';

class PrimerScreen extends StatefulWidget {
  const PrimerScreen({super.key, required this.args});
  final PrimerArgs args;

  /// The cards shown for [args]: one card for `onlyCard`, core cards on the
  /// first run, otherwise core cards plus every reached route's card.
  static List<PrimerCard> cardsFor(PrimerArgs args, int reachedRoute) {
    final only = args.onlyCard;
    if (only != null) {
      final match = primerCards.where((c) => c.id == only).toList();
      if (match.isNotEmpty) return match;
    }
    return [
      for (final c in primerCards)
        if (c.route == null || (!args.firstRun && c.route! <= reachedRoute)) c,
    ];
  }

  @override
  State<PrimerScreen> createState() => _PrimerScreenState();
}

class _PrimerScreenState extends State<PrimerScreen> {
  late final List<PrimerCard> _cards = PrimerScreen.cardsFor(widget.args, Progress.instance.reachedRoute);
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _markSeen());
  }

  void _markSeen() {
    if (!mounted) return;
    Progress.instance.markPrimerSeen(_cards[_index].id);
  }

  void _finish() {
    final nav = Navigator.of(context);
    if (widget.args.firstRun) {
      nav.pushReplacementNamed(Routes.hub);
    } else {
      nav.pop();
    }
  }

  void _next() {
    if (_index >= _cards.length - 1) {
      _finish();
      return;
    }
    setState(() => _index++);
    _markSeen();
  }

  @override
  Widget build(BuildContext context) {
    final card = _cards[_index];
    final last = _index == _cards.length - 1;
    final m = S.margin(context);
    final reduce = Settings.reduceMotionOf(context);
    return PopScope(
      canPop: !widget.args.firstRun,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: PaperScaffold(
        title: "Musher's Primer",
        child: Padding(
          padding: EdgeInsets.fromLTRB(m, 0, m, S.x3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: AnimatedSwitcher(
                  duration: reduce ? M.screenReduced : M.screen,
                  switchInCurve: M.curve,
                  child: KeyedSubtree(
                    key: ValueKey(card.id),
                    child: _CardPage(card: card),
                  ),
                ),
              ),
              const SizedBox(height: S.x2),
              Row(
                children: [
                  if (_cards.length > 1) ...[
                    _Dots(count: _cards.length, index: _index),
                    const SizedBox(width: S.x4),
                  ],
                  Expanded(child: PrimaryButton(label: last ? 'Got it' : 'Next', onPressed: _next)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardPage extends StatelessWidget {
  const _CardPage({required this.card});
  final PrimerCard card;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: S.x2),
          Semantics(header: true, child: Text(card.title, style: T.heading)),
          const SizedBox(height: S.x1),
          Text(card.body, style: T.body.copyWith(color: C.inkSoft)),
          const SizedBox(height: S.x3),
          Expanded(child: MiniFloe(key: ValueKey('mini_${card.id}'), rows: card.rows, title: card.title)),
        ],
      );
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});
  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Card ${index + 1} of $count',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < count; i++)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == index ? 16 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: i == index ? C.ink : C.paperShade,
                  border: Border.all(color: C.ink.withValues(alpha: 0.5), width: 1),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
      );
}
