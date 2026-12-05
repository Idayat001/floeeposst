import 'package:flutter/material.dart';

import '../audio/sfx.dart';
import '../data/levels.dart';
import '../ui/tokens.dart';
import '../ui/widgets/chart_icon.dart';
import '../ui/widgets/chart_paper.dart';

/// Hub top bar: fish and compass counters at left, four glyph buttons at
/// right (GDD §4.2).
class HubTopBar extends StatelessWidget {
  const HubTopBar({
    super.key,
    required this.fish,
    required this.compass,
    required this.onPennants,
    required this.onDiary,
    required this.onKennel,
    required this.onRules,
  });

  final int fish;
  final int compass;
  final VoidCallback onPennants;
  final VoidCallback onDiary;
  final VoidCallback onKennel;
  final VoidCallback onRules;

  @override
  Widget build(BuildContext context) {
    final m = S.margin(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(m, S.x1, m - S.x2, 0),
      child: Row(
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Counter(glyph: ChartGlyph.fish, value: fish, label: '$fish fish'),
                  const SizedBox(width: S.x4),
                  _Counter(
                    glyph: ChartGlyph.compass,
                    value: compass,
                    label: '$compass compass ${compass == 1 ? 'charge' : 'charges'}',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: S.x2),
          GlyphButton(
            key: const ValueKey('hub-pennants'),
            glyph: ChartGlyph.pennant,
            label: 'Pennants',
            onTap: onPennants,
          ),
          GlyphButton(key: const ValueKey('hub-diary'), glyph: ChartGlyph.book, label: 'Trail Diary', onTap: onDiary),
          GlyphButton(key: const ValueKey('hub-kennel'), glyph: ChartGlyph.kennel, label: 'Kennel', onTap: onKennel),
          GlyphButton(
            key: const ValueKey('hub-rules'),
            glyph: ChartGlyph.clipboard,
            label: 'Station Rules',
            onTap: onRules,
          ),
        ],
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({required this.glyph, required this.value, required this.label});
  final ChartGlyph glyph;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    excludeSemantics: true,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: S.minTap),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ChartIcon(glyph, size: 24),
          const SizedBox(width: S.x1 + 2),
          Text('$value', style: T.hud.copyWith(color: C.ink)),
        ],
      ),
    ),
  );
}

/// A 48 dp glyph-only button; long-press shows its name.
class GlyphButton extends StatelessWidget {
  const GlyphButton({super.key, required this.glyph, required this.label, required this.onTap});
  final ChartGlyph glyph;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: Tooltip(
      message: label,
      triggerMode: TooltipTriggerMode.longPress,
      excludeFromSemantics: true,
      decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(8)),
      textStyle: T.label.copyWith(color: C.paper, letterSpacing: 0.4),
      child: InkResponse(
        onTap: () {
          Sfx.play(SfxId.menu);
          onTap();
        },
        radius: 26,
        highlightColor: C.paperShade,
        child: SizedBox.square(
          dimension: S.minTap,
          child: Center(child: ChartIcon(glyph, size: 26)),
        ),
      ),
    ),
  );
}

/// Five page dots with route numbers under the dial (48 dp hit areas).
class RouteDots extends StatelessWidget {
  const RouteDots({super.key, required this.page, required this.reached, required this.onTap});

  /// Current carousel page (fractional while swiping).
  final double page;

  /// Whether each route is reached.
  final List<bool> reached;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final routes = LevelRepo.instance.routes;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [for (var i = 0; i < routes.length; i++) _dot(i, routes[i].name)],
    );
  }

  Widget _dot(int i, String name) {
    final current = page.round() == i;
    final r = reached[i];
    return Semantics(
      button: true,
      selected: current,
      label: 'Route ${i + 1}, $name${r ? '' : ', not reached yet'}',
      excludeSemantics: true,
      child: InkResponse(
        key: ValueKey('hub-dot-$i'),
        onTap: () => onTap(i),
        radius: 24,
        child: SizedBox.square(
          dimension: S.minTap,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: current ? 30 : 26,
              height: current ? 30 : 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: current ? C.ink : (r ? C.paper : C.paperShade),
                border: Border.all(color: r || current ? C.ink : C.inkSoft, width: current ? 0 : 1.5),
              ),
              child: ClipOval(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (!r && !current) const CustomPaint(painter: HatchPainter(spacing: 4)),
                    Center(
                      child: FittedBox(
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: Text(
                            '${i + 1}',
                            style: T.label.copyWith(
                              color: current ? C.paper : (r ? C.ink : C.inkSoft),
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
