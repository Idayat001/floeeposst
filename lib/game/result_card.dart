// All Mail Delivered (GDD §4.5): a parcel-label card with a perforated top
// slides up over the floe. Pawprints are pressed on one by one (180 ms
// apart, sound `paw`) and the fish count up. Finales turn it into a Route
// Complete postcard; floe 60 into the last postcard; the Daily Dispatch
// has its own lines.

import 'package:flutter/material.dart';

import '../audio/sfx.dart';
import '../data/levels.dart';
import '../data/routes.dart';
import '../state/pennants.dart';
import '../state/progress.dart';
import '../ui/sprites.dart';
import '../ui/tokens.dart';
import '../ui/widgets/buttons.dart';
import '../ui/widgets/chart_icon.dart';
import '../ui/widgets/paper.dart';
import 'floe_controller.dart';

enum ResultKind { campaign, finale, last, daily }

class ResultCard extends StatefulWidget {
  const ResultCard({
    super.key,
    required this.controller,
    required this.reduceMotion,
    required this.onNext,
    required this.onTryAgain,
    required this.onDial,
  });

  final FloeController controller;
  final bool reduceMotion;

  /// Next Floe / On to {route}.
  final VoidCallback onNext;

  /// Try for Fewer.
  final VoidCallback onTryAgain;

  /// Back to the Dial.
  final VoidCallback onDial;

  static ResultKind kindOf(FloeController c) {
    if (c.isDaily) return ResultKind.daily;
    final next = LevelRepo.instance.next(c.level.id);
    if (next == null) return ResultKind.last;
    if (c.level.finale) return ResultKind.finale;
    return ResultKind.campaign;
  }

  @override
  State<ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends State<ResultCard> with SingleTickerProviderStateMixin {
  static const double _pawStart = 260;
  static const double _pawGap = 180;
  static const double _pawPress = 180;
  static const double _fishMs = 520;

  late final AnimationController _a;
  int _pawsSounded = 0;
  late final int _paws;
  late final int _fish;

  double get _totalMs => _pawStart + 3 * _pawGap + 120 + _fishMs;

  @override
  void initState() {
    super.initState();
    final r = widget.controller.reward;
    _paws = r?.paws ?? Progress.pawsFor(widget.controller.slides, widget.controller.level.par);
    _fish = r?.fish ?? 0;
    _a = AnimationController(vsync: this, duration: Duration(milliseconds: _totalMs.round()));
    if (widget.reduceMotion) {
      _a.value = 1;
      if (_paws > 0) Sfx.play(SfxId.paw);
    } else {
      _a.addListener(_sounds);
      _a.forward();
    }
  }

  void _sounds() {
    final ms = _a.value * _totalMs;
    while (_pawsSounded < _paws && ms >= _pawStart + _pawsSounded * _pawGap) {
      _pawsSounded++;
      Sfx.play(SfxId.paw);
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final r = c.reward;
    final kind = ResultCard.kindOf(c);
    final level = c.level;
    final m = S.margin(context);

    final lines = <Widget>[];
    String title;
    String? subtitle;
    int? artRoute;
    switch (kind) {
      case ResultKind.campaign:
        title = 'All Mail Delivered';
        subtitle = 'Floe ${level.id} · ${level.title}';
      case ResultKind.finale:
        title = 'Route Complete';
        subtitle = '${routeInfos[level.route + 1].name} is open';
        artRoute = level.route;
      case ResultKind.last:
        title = 'All Mail Delivered';
        subtitle = 'Every route delivered. Thank you, musher.';
        artRoute = level.route;
      case ResultKind.daily:
        title = 'Daily Dispatch delivered';
        subtitle = null;
    }

    final Widget fishLine;
    if (kind == ResultKind.daily && c.alreadyDeliveredToday) {
      fishLine = Text('Already delivered today', style: T.body.copyWith(color: C.inkSoft));
    } else if (_fish > 0) {
      fishLine = _FishLine(fish: _fish, anim: _a, startMs: _pawStart + 3 * _pawGap + 120, totalMs: _totalMs);
    } else {
      fishLine = const SizedBox.shrink();
    }
    lines.add(Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: S.x6,
      runSpacing: S.x2,
      children: [
        _PawRow(paws: _paws, anim: _a, totalMs: _totalMs),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Slides ${c.slides} · Par ${level.par}', style: T.hud.copyWith(color: C.inkSoft, fontSize: 16)),
            fishLine,
          ],
        ),
      ],
    ));
    if (r != null && r.newBest && kind != ResultKind.daily) {
      lines.add(Padding(
        padding: const EdgeInsets.only(top: S.x2),
        child: Text('New best!', style: T.body.copyWith(color: C.lichen, fontWeight: FontWeight.w600)),
      ));
    }
    for (final id in r?.pennants ?? const <String>[]) {
      lines.add(_IconLine(glyph: ChartGlyph.pennant, text: 'Pennant: ${pennantById(id).name}'));
    }
    for (var i = 0; i < (r?.compassGained ?? 0); i++) {
      lines.add(const _IconLine(glyph: ChartGlyph.compass, text: '+1 compass charge'));
    }
    if (kind == ResultKind.daily) {
      lines.add(Padding(
        padding: const EdgeInsets.only(top: S.x1),
        child: Text('Streak ${Progress.instance.streak}', style: T.body),
      ));
    }

    final buttons = <Widget>[];
    switch (kind) {
      case ResultKind.campaign:
        buttons.add(PrimaryButton(label: 'Next Floe', onPressed: widget.onNext));
        buttons.add(_SecondaryRow(children: [
          InkButton(label: 'Try for Fewer', onPressed: widget.onTryAgain),
          InkButton(label: 'Back to the Dial', onPressed: widget.onDial),
        ]));
      case ResultKind.finale:
        buttons.add(PrimaryButton(label: 'On to ${routeInfos[level.route + 1].name}', onPressed: widget.onNext));
        buttons.add(_SecondaryRow(children: [InkButton(label: 'Back to the Dial', onPressed: widget.onDial)]));
      case ResultKind.last:
      case ResultKind.daily:
        buttons.add(PrimaryButton(label: 'Back to the Dial', onPressed: widget.onDial));
        buttons.add(_SecondaryRow(children: [InkButton(label: 'Try for Fewer', onPressed: widget.onTryAgain)]));
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
      child: PaperSheet(
        perforated: true,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(m + S.x1, S.x4, m + S.x1, S.x2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (artRoute != null) ...[
                RouteArt(route: artRoute),
                const SizedBox(height: S.x3),
              ],
              Semantics(
                header: true,
                liveRegion: true,
                child: kind == ResultKind.finale
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(title.toUpperCase(), style: T.display.copyWith(fontSize: 34)),
                      )
                    : Text(title, style: T.title),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: S.x1),
                Text(subtitle, style: T.heading.copyWith(color: C.inkSoft, fontWeight: FontWeight.w500)),
              ],
              const SizedBox(height: S.x3),
              ...lines,
              const SizedBox(height: S.x4),
              ...buttons,
            ],
          ),
        ),
      ),
    );
  }
}

class _SecondaryRow extends StatelessWidget {
  const _SecondaryRow({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: S.x2),
        child: Wrap(spacing: S.x3, runSpacing: 0, children: children),
      );
}

class _IconLine extends StatelessWidget {
  const _IconLine({required this.glyph, required this.text});
  final ChartGlyph glyph;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: S.x1),
        child: Row(
          children: [
            ChartIcon(glyph, size: 20, color: C.ink, fill: C.survey),
            const SizedBox(width: S.x2),
            Expanded(child: Text(text, style: T.body)),
          ],
        ),
      );
}

/// Three pawprints; earned ones are pressed on, 180 ms apart.
class _PawRow extends StatelessWidget {
  const _PawRow({required this.paws, required this.anim, required this.totalMs});
  final int paws;
  final Animation<double> anim;
  final double totalMs;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$paws of 3 pawprints',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: anim,
        builder: (context, _) {
          final ms = anim.value * totalMs;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++) ...[
                _paw(i, ms),
                if (i < 2) const SizedBox(width: S.x2),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _paw(int i, double ms) {
    const size = 34.0;
    final blank = const ChartIcon(ChartGlyph.paw, size: size, color: C.paperShade);
    if (i >= paws) return blank;
    final t = ((ms - _ResultCardState._pawStart - i * _ResultCardState._pawGap) / _ResultCardState._pawPress)
        .clamp(0.0, 1.0);
    if (t <= 0) return blank;
    final scale = 1.4 - 0.4 * Curves.easeOutBack.transform(t);
    return Stack(
      alignment: Alignment.center,
      children: [
        blank,
        Opacity(
          opacity: Curves.easeOut.transform(t),
          child: Transform.scale(scale: scale, child: const ChartIcon(ChartGlyph.paw, size: size, color: C.ink)),
        ),
      ],
    );
  }
}

class _FishLine extends StatelessWidget {
  const _FishLine({required this.fish, required this.anim, required this.startMs, required this.totalMs});
  final int fish;
  final Animation<double> anim;
  final double startMs;
  final double totalMs;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '+$fish fish',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: anim,
        builder: (context, _) {
          final ms = anim.value * totalMs;
          final t = ((ms - startMs) / (totalMs - startMs)).clamp(0.0, 1.0);
          final shown = (fish * Curves.easeOutCubic.transform(t)).round();
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ChartIcon(ChartGlyph.fish, size: 24, color: C.ink, fill: C.paperShade),
              const SizedBox(width: S.x2),
              Text('+$shown fish', style: T.hud.copyWith(color: C.ink, fontSize: 20)),
            ],
          );
        },
      ),
    );
  }
}

/// Route postcard art (`assets/images/ui/route_{n}.png`), with a painted
/// stand-in while the art is missing.
class RouteArt extends StatelessWidget {
  const RouteArt({super.key, required this.route});
  final int route;

  @override
  Widget build(BuildContext context) {
    final fallback = CustomPaint(painter: _PostcardPainter(route));
    return Semantics(
      image: true,
      label: '${routeInfos[route].name} postcard',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: 92,
          width: double.infinity,
          child: Sprites.enabled
              ? Image.asset(
                  'assets/images/ui/route_${route + 1}.png',
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, 0.1),
                  errorBuilder: (context, e, s) => fallback,
                )
              : fallback,
        ),
      ),
    );
  }
}

class _PostcardPainter extends CustomPainter {
  _PostcardPainter(this.route);
  final int route;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: route == 4 ? const [Color(0xFF0E1E33), C.sea] : const [C.seaSwell, C.sea],
          ).createShader(r));
    if (route == 4) {
      final band = Rect.fromLTWH(-size.width * 0.1, -size.height * 0.3, size.width * 1.2, size.height * 0.8);
      canvas.drawOval(
          band,
          Paint()
            ..shader = RadialGradient(colors: [C.aurora.withValues(alpha: 0.4), C.aurora.withValues(alpha: 0)])
                .createShader(band));
    }
    // a slab of ice with a sled on it, lit from the upper left
    final cx = size.width * 0.5, cy = size.height * 0.62;
    final top = Path()
      ..moveTo(cx - size.width * 0.3, cy)
      ..lineTo(cx - size.width * 0.18, cy - size.height * 0.22)
      ..lineTo(cx + size.width * 0.26, cy - size.height * 0.22)
      ..lineTo(cx + size.width * 0.34, cy)
      ..close();
    final face = Path()
      ..moveTo(cx - size.width * 0.3, cy)
      ..lineTo(cx + size.width * 0.34, cy)
      ..lineTo(cx + size.width * 0.34, cy + size.height * 0.1)
      ..lineTo(cx - size.width * 0.3, cy + size.height * 0.1)
      ..close();
    canvas.drawPath(face, Paint()..color = C.iceSide);
    canvas.drawPath(top, Paint()..color = C.iceTop);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx + size.width * 0.02, cy - size.height * 0.11), width: 26, height: 10),
            const Radius.circular(3)),
        Paint()..color = C.survey);
    final tp = TextPainter(
      text: TextSpan(
          text: routeInfos[route].name.toUpperCase(),
          style: T.label.copyWith(color: C.iceTop, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width - 24);
    tp.paint(canvas, const Offset(12, 10));
  }

  @override
  bool shouldRepaint(_PostcardPainter old) => old.route != route;
}
