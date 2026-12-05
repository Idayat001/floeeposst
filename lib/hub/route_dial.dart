import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/levels.dart';
import '../engine/floe.dart';
import '../state/progress.dart';
import '../ui/tokens.dart';
import '../ui/widgets/chart_icon.dart';
import 'dial_painters.dart';
import 'route_art.dart';

/// Hub-side reading of [Progress] for one route. Computed from the per-floe
/// API (`isDelivered`, `isUnlocked`, `best`) so it is exact whatever stage
/// the Progress implementation is at.
class RouteStatus {
  RouteStatus(this.route, Progress p)
    : reached = p.isUnlocked(route.firstId),
      states = [
        for (final l in route.levels)
          p.isDelivered(l.id)
              ? NotchState.delivered
              : !p.isUnlocked(l.id)
              ? NotchState.closed
              : l.id == p.nextFloeId
              ? NotchState.next
              : NotchState.open,
      ],
      paws = [for (final l in route.levels) p.best(l.id)?.paws ?? 0];

  final RouteData route;

  /// A route is reached when its first floe is open.
  final bool reached;
  final List<NotchState> states;
  final List<int> paws;

  int get pawTotal => paws.fold(0, (a, b) => a + b);
  int get pawMax => route.levels.length * 3;
}

/// One route dial: a ring of floe notches round the route's art.
class RouteDial extends StatelessWidget {
  const RouteDial({
    super.key,
    required this.status,
    required this.diameter,
    required this.onNotch,
    this.pulse,
    this.turn = 0,
    this.parallax = 0,
  });

  final RouteStatus status;
  final double diameter;

  /// Tapped notch (open or closed; the hub decides what happens).
  final void Function(FloeLevel level, NotchState state) onNotch;

  /// Scale animation for the next-floe notch (null = still).
  final Animation<double>? pulse;

  /// Bezel rotation (radians) and art parallax (-1..1) from the carousel.
  final double turn;
  final double parallax;

  @override
  Widget build(BuildContext context) {
    final route = status.route;
    final geo = DialGeometry(diameter, route.levels.length);
    final c = geo.center;
    final scaler = MediaQuery.textScalerOf(context);
    final previousFinale = route.index == 0 ? '' : LevelRepo.instance.routes[route.index - 1].info.finaleTitle;
    final plateW = geo.artR * 1.5;

    return Semantics(
      container: true,
      label: status.reached
          ? 'Route ${route.index + 1}, ${route.name}. ${status.pawTotal} of ${status.pawMax} pawprints.'
          : 'Route ${route.index + 1}, ${route.name}. Opens after $previousFinale.',
      child: SizedBox.square(
        dimension: diameter,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: DialBodyPainter(geo: geo, states: status.states, paws: status.paws, turn: turn),
              ),
            ),
            // Route art clipped to a circle, with its ink rim.
            Positioned(
              left: c.dx - geo.artR,
              top: c.dy - geo.artR,
              width: geo.artR * 2,
              height: geo.artR * 2,
              child: ExcludeSemantics(
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: C.ink, width: 2),
                  ),
                  child: ClipOval(
                    child: RouteArt(route: route.index, parallax: parallax, greyed: !status.reached),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: ArcLabelPainter(
                    text: route.name,
                    center: c,
                    radius: geo.artR - 1,
                    fontSize: scaler.scale(15).clamp(12.0, 22.0),
                  ),
                ),
              ),
            ),
            // Tally (or the "opens after" note) on a paper plate at the
            // inner bottom of the art.
            Positioned(
              left: c.dx - plateW / 2,
              width: plateW,
              top: c.dy + geo.artR * (status.reached ? 0.42 : 0.05),
              child: ExcludeSemantics(child: Center(child: status.reached ? _tally() : _opensAfter(previousFinale))),
            ),
            for (var i = 0; i < route.levels.length; i++)
              Positioned(
                left: geo.notchCenter(i).dx - DialGeometry.notch / 2,
                top: geo.notchCenter(i).dy - DialGeometry.notch / 2,
                child: _Notch(
                  level: route.levels[i],
                  state: status.states[i],
                  paws: status.paws[i],
                  pulse: status.states[i] == NotchState.next ? pulse : null,
                  onTap: () => onNotch(route.levels[i], status.states[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _plate(Widget child) => Container(
    padding: const EdgeInsets.symmetric(horizontal: S.x3, vertical: S.x1),
    decoration: BoxDecoration(
      color: C.paper.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(10),
      boxShadow: [BoxShadow(color: C.ink.withValues(alpha: 0.2), offset: const Offset(0, 2), blurRadius: 6)],
    ),
    child: child,
  );

  Widget _tally() => _plate(
    Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ChartIcon(ChartGlyph.paw, size: 18),
        const SizedBox(width: S.x1),
        Flexible(
          child: Text(
            '${status.pawTotal} / ${status.pawMax}',
            key: ValueKey('hub-tally-${status.route.index}'),
            maxLines: 1,
            overflow: TextOverflow.fade,
            softWrap: false,
            style: T.hud.copyWith(color: C.ink),
          ),
        ),
      ],
    ),
  );

  Widget _opensAfter(String finale) => _plate(
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ChartIcon(ChartGlyph.lock, size: 20, color: C.inkSoft),
        const SizedBox(height: 2),
        Text(
          'Opens after $finale',
          textAlign: TextAlign.center,
          maxLines: 3,
          style: T.body.copyWith(fontWeight: FontWeight.w600, height: 1.2),
        ),
      ],
    ),
  );
}

class _Notch extends StatelessWidget {
  const _Notch({required this.level, required this.state, required this.paws, required this.onTap, this.pulse});

  final FloeLevel level;
  final NotchState state;
  final int paws;
  final VoidCallback onTap;
  final Animation<double>? pulse;

  String get _semantics => switch (state) {
    NotchState.delivered =>
      'Floe ${level.id}, ${level.title}. Delivered, $paws ${paws == 1 ? 'pawprint' : 'pawprints'}.',
    NotchState.next => 'Floe ${level.id}, ${level.title}. Next floe.',
    NotchState.open => 'Floe ${level.id}, ${level.title}. Open.',
    NotchState.closed => 'Floe ${level.id}. Closed. Deliver floe ${level.id - 1} first.',
  };

  @override
  Widget build(BuildContext context) {
    final numeral = switch (state) {
      NotchState.delivered => C.paper,
      NotchState.next => C.ink,
      NotchState.open => C.ink,
      NotchState.closed => C.inkSoft,
    };
    Widget disc = SizedBox.square(
      dimension: DialGeometry.notch,
      child: CustomPaint(
        painter: NotchPainter(state),
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: FittedBox(
            child: Text('${level.id}', style: T.stencil.copyWith(color: numeral, height: 1)),
          ),
        ),
      ),
    );
    final p = pulse;
    if (p != null) disc = ScaleTransition(scale: p, child: disc);
    return Semantics(
      button: true,
      enabled: state != NotchState.closed,
      label: _semantics,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('hub-notch-${level.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: disc,
      ),
    );
  }
}

/// Picks a dial diameter for the space a carousel page offers.
double dialDiameterFor({
  required double width,
  required double height,
  required double screenHeight,
  required int count,
}) {
  final d = math.min(math.min(width - 48, height), math.min(0.62 * screenHeight, 460.0));
  return math.max(d, math.min(DialGeometry.minDiameterFor(count), math.min(width, height)));
}
