// HUD, lesson tip, notes, bottom bar and arrow pad for the floe screen
// (GDD §4.3). Text sits straight on the sea in iceTop, no panels.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/floe.dart';
import '../state/progress.dart';
import '../ui/tokens.dart';
import '../ui/widgets/chart_icon.dart';
import '../ui/widgets/paper.dart';
import 'floe_controller.dart';

const _onSea = C.iceTop;

class FloeHud extends StatelessWidget {
  const FloeHud({super.key, required this.title, required this.slides, required this.par, required this.onBack});

  final String title;
  final int slides;
  final int par;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final m = S.margin(context);
    final paws = Progress.pawsFor(slides, par);
    return Padding(
      padding: EdgeInsets.fromLTRB(m - S.x3, S.x1, m, 0),
      child: Row(
        children: [
          BackGlyphButton(onPressed: onBack, color: _onSea, label: 'Hold the Team'),
          const SizedBox(width: S.x1),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: T.heading.copyWith(color: _onSea)),
                Semantics(
                  liveRegion: true,
                  child: Text('Slides $slides · Par $par',
                      maxLines: 1, style: T.hud.copyWith(fontSize: 16, color: _onSea.withValues(alpha: 0.86))),
                ),
              ],
            ),
          ),
          Semantics(
            label: '$paws ${paws == 1 ? 'pawprint' : 'pawprints'} at this count',
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 1; i <= 3; i++)
                  Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 220),
                      opacity: i <= paws ? 1 : 0.25,
                      child: const ChartIcon(ChartGlyph.paw, size: 20, color: _onSea),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The lesson's one-line tip, under the HUD.
class LessonTip extends StatelessWidget {
  const LessonTip(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final m = S.margin(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(m, S.x2, m, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2, right: S.x2),
            child: ChartIcon(ChartGlyph.clipboard, size: 18, color: C.aurora),
          ),
          Expanded(
            child: Text(text, style: T.body.copyWith(color: _onSea, fontSize: 15, height: 1.3)),
          ),
        ],
      ),
    );
  }
}

/// A calm note that slides in above the bottom bar.
class FloeNoteBanner extends StatelessWidget {
  const FloeNoteBanner({super.key, required this.note, required this.reduceMotion});
  final FloeNote note;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final showing = note != FloeNote.none;
    final warn = note == FloeNote.noWay;
    final d = reduceMotion ? const Duration(milliseconds: 120) : const Duration(milliseconds: 260);
    return AnimatedSlide(
      offset: showing ? Offset.zero : const Offset(0, 0.6),
      duration: d,
      curve: M.curve,
      child: AnimatedOpacity(
        opacity: showing ? 1 : 0,
        duration: d,
        child: showing
            ? Semantics(
                liveRegion: true,
                child: Container(
                  margin: EdgeInsets.symmetric(horizontal: S.margin(context)),
                  padding: const EdgeInsets.symmetric(horizontal: S.x4, vertical: S.x3),
                  decoration: BoxDecoration(
                    color: warn ? C.dusk : C.paper,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [BoxShadow(color: C.ink.withValues(alpha: 0.3), offset: const Offset(0, 3), blurRadius: 8)],
                  ),
                  child: Row(
                    children: [
                      ChartIcon(note == FloeNote.reading ? ChartGlyph.compass : ChartGlyph.bell,
                          size: 20, color: warn ? C.paper : C.ink),
                      const SizedBox(width: S.x3),
                      Expanded(
                        child: Text(note.text, style: T.body.copyWith(color: warn ? C.paper : C.ink, fontSize: 15)),
                      ),
                    ],
                  ),
                ),
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}

/// Undo · Start Again · Compass (c) · and on route 5 the Pip / Juno tags.
class FloeBar extends StatelessWidget {
  const FloeBar({super.key, required this.controller, required this.reduceMotion, required this.onRestart});

  final FloeController controller;
  final bool reduceMotion;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final can = c.slides > 0 && !c.won;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: S.margin(context) - S.x2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _Pulse(
              on: c.stuck && can && !reduceMotion,
              child: BarButton(
                glyph: ChartGlyph.undo,
                label: 'Undo',
                emphasis: c.stuck && can,
                onTap: can ? c.undo : null,
              ),
            ),
          ),
          Expanded(child: BarButton(glyph: ChartGlyph.restart, label: 'Start Again', onTap: can ? onRestart : null)),
          Expanded(
            child: ListenableBuilder(
              listenable: Progress.instance,
              builder: (context, _) => BarButton(
                glyph: ChartGlyph.compass,
                label: 'Compass (${Progress.instance.compass})',
                glyphFill: c.hint != null ? C.aurora : null,
                onTap: c.won || c.readingIce ? null : c.useCompass,
              ),
            ),
          ),
          if (c.level.sledCount > 1)
            for (var s = 0; s < c.level.sledCount; s++)
              Expanded(
                child: SledTag(
                  letter: s == 0 ? 'P' : 'J',
                  name: FloeController.sledNames[s],
                  selected: c.selected == s,
                  onTap: () => c.select(s),
                ),
              ),
        ],
      ),
    );
  }
}

class BarButton extends StatelessWidget {
  const BarButton({
    super.key,
    required this.glyph,
    required this.label,
    required this.onTap,
    this.glyphFill,
    this.emphasis = false,
  });

  final ChartGlyph glyph;
  final String label;
  final VoidCallback? onTap;
  final Color? glyphFill;

  /// Draws an ink-free emphasis ring (used with the stuck note).
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = enabled ? _onSea : _onSea.withValues(alpha: 0.38);
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        highlightColor: C.iceTop.withValues(alpha: 0.08),
        splashColor: C.iceTop.withValues(alpha: 0.12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60, minWidth: S.minTap),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: S.x2, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 34,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: emphasis
                      ? BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: C.paper, width: 1.5),
                        )
                      : null,
                  child: ChartIcon(glyph, size: 24, color: color, fill: glyphFill),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: T.label.copyWith(color: color, letterSpacing: 0.3, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A sled's tag in the bar: letter disc + name; the driven sled is filled.
class SledTag extends StatelessWidget {
  const SledTag({super.key, required this.letter, required this.name, required this.selected, required this.onTap});
  final String letter;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: selected ? '$name, driving' : 'Drive $name',
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60, minWidth: S.minTap),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: S.x2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? C.survey : Colors.transparent,
                    border: Border.all(color: _onSea, width: 2),
                  ),
                  child: Text(letter,
                      style: T.button.copyWith(color: selected ? C.ink : _onSea, fontSize: 16, height: 1)),
                ),
                const SizedBox(height: 2),
                Text(name,
                    maxLines: 1,
                    style: T.label.copyWith(
                      color: _onSea,
                      fontSize: 13,
                      letterSpacing: 0.3,
                      decoration: selected ? TextDecoration.underline : null,
                      decorationColor: _onSea,
                    )),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Pulse extends StatefulWidget {
  const _Pulse({required this.on, required this.child});
  final bool on;
  final Widget child;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    if (widget.on) _a.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_Pulse old) {
    super.didUpdateWidget(old);
    if (widget.on && !_a.isAnimating) {
      _a.repeat(reverse: true);
    } else if (!widget.on && _a.isAnimating) {
      _a.stop();
      _a.value = 0;
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
        scale: Tween(begin: 1.0, end: 1.08).chain(CurveTween(curve: Curves.easeInOut)).animate(_a),
        child: widget.child,
      );
}

/// Optional 4-way pad (Station Rules → Arrow pad).
class ArrowPad extends StatelessWidget {
  const ArrowPad({super.key, required this.onDir});
  final ValueChanged<Dir> onDir;

  static const double keySize = 52;

  @override
  Widget build(BuildContext context) {
    Widget k(Dir d, String name, double turns) => _PadKey(
          label: 'Slide $name',
          turns: turns,
          onTap: () => onDir(d),
        );
    return SizedBox(
      height: keySize * 2 + S.x1,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          k(Dir.left, 'left', -0.25),
          const SizedBox(width: S.x1),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              k(Dir.up, 'up', 0),
              const SizedBox(height: S.x1),
              k(Dir.down, 'down', 0.5),
            ],
          ),
          const SizedBox(width: S.x1),
          k(Dir.right, 'right', 0.25),
        ],
      ),
    );
  }
}

class _PadKey extends StatelessWidget {
  const _PadKey({required this.label, required this.turns, required this.onTap});
  final String label;
  final double turns;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: C.seaSwell,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: _onSea.withValues(alpha: 0.35)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: SizedBox.square(
              dimension: ArrowPad.keySize,
              child: Center(
                child: Transform.rotate(
                  angle: turns * math.pi * 2,
                  child: const ChartIcon(ChartGlyph.arrowUp, size: 26, color: _onSea),
                ),
              ),
            ),
          ),
        ),
      );
}
