// Pennants (GDD §4.11): 18 pennants hung on three strings of six. Earned ones
// are coloured with their glyph; unearned ones are dashed outlines. Each
// string is followed by its six pennants' names and conditions.
import 'package:flutter/material.dart';

import '../side/pennant_flag.dart';
import '../state/pennants.dart';
import '../state/progress.dart';
import '../ui/tokens.dart';
import '../ui/widgets/chart_icon.dart';
import '../ui/widgets/paper.dart';

class PennantsScreen extends StatelessWidget {
  const PennantsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final m = S.margin(context);
    return PaperScaffold(
      title: 'Pennants',
      child: ListenableBuilder(
        listenable: Progress.instance,
        builder: (context, _) {
          final earned = Progress.instance.pennants;
          final flown = pennantList.where((p) => earned.contains(p.id)).length;
          return ListView(
            padding: EdgeInsets.fromLTRB(m, 0, m, S.x8),
            children: [
              Text('$flown of ${pennantList.length} flown', style: T.label),
              for (var row = 0; row < 3; row++) ...[
                const SizedBox(height: S.x6),
                _String(pennants: pennantList.sublist(row * 6, row * 6 + 6), earned: earned),
                const SizedBox(height: S.x3),
                for (final p in pennantList.sublist(row * 6, row * 6 + 6)) _Entry(pennant: p, earned: earned.contains(p.id)),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// One string of six hanging pennants.
class _String extends StatelessWidget {
  const _String({required this.pennants, required this.earned});
  final List<Pennant> pennants;
  final Set<String> earned;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: LayoutBuilder(builder: (context, c) {
          final slot = c.maxWidth / pennants.length;
          final fw = (slot * 0.78).clamp(24.0, 56.0);
          const sag = 14.0;
          return SizedBox(
            height: fw * 1.1 + sag + 4,
            child: Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: BuntingString(sag: sag))),
                for (var i = 0; i < pennants.length; i++)
                  Positioned(
                    left: slot * i + (slot - fw) / 2,
                    // Follow the string's sag (quadratic, deepest mid-way).
                    top: BuntingString.yAt((slot * (i + 0.5)) / c.maxWidth, sag) - 1,
                    child: PennantFlag(pennant: pennants[i], earned: earned.contains(pennants[i].id), width: fw),
                  ),
              ],
            ),
          );
        }),
      );

}

class _Entry extends StatelessWidget {
  const _Entry({required this.pennant, required this.earned});
  final Pennant pennant;
  final bool earned;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '${pennant.name}, ${earned ? 'flown' : 'not yet flown'}. ${pennant.condition}',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: S.x2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PennantFlag(pennant: pennant, earned: earned, width: 28),
              const SizedBox(width: S.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            pennant.name,
                            style: T.heading.copyWith(fontSize: 17, color: earned ? C.ink : C.inkSoft),
                          ),
                        ),
                        if (earned) ...[
                          const SizedBox(width: S.x2),
                          const ChartIcon(ChartGlyph.check, size: 18, color: C.lichen),
                        ],
                      ],
                    ),
                    Text(pennant.condition, style: T.body.copyWith(fontSize: 15, color: C.inkSoft)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
