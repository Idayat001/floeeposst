// Small helpers shared by the side screens (phase 07): date words, a dashed
// outline painter helper and the turn-glyph used by link rows.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../ui/tokens.dart';
import '../ui/widgets/chart_icon.dart';

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// "Friday, 4 December".
String longDate(DateTime d) => '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

/// "4 Dec".
String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1].substring(0, 3)}';

/// "F" (first letter of the weekday).
String weekdayInitial(DateTime d) => _weekdays[d.weekday - 1].substring(0, 1);

/// The local calendar date of [d] at midnight.
DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// Draws [path] as a dashed stroke with [paint].
void drawDashedPath(Canvas canvas, Path path, Paint paint, {double dash = 5, double gap = 4}) {
  for (final ui.PathMetric m in path.computeMetrics()) {
    var d = 0.0;
    while (d < m.length) {
      canvas.drawPath(m.extractPath(d, (d + dash).clamp(0, m.length)), paint);
      d += dash + gap;
    }
  }
}

/// Paints 45° chart hatching (ink at 12%) inside [rect].
void paintHatch(Canvas canvas, Rect rect, {double spacing = 6, Color? color}) {
  final p = Paint()
    ..color = color ?? C.ink.withValues(alpha: 0.12)
    ..strokeWidth = 1;
  canvas.save();
  canvas.clipRect(rect);
  for (var x = rect.left - rect.height; x < rect.right; x += spacing) {
    canvas.drawLine(Offset(x, rect.bottom), Offset(x + rect.height, rect.top), p);
  }
  canvas.restore();
}

/// A "go on" chevron: the back glyph mirrored.
class ForwardGlyph extends StatelessWidget {
  const ForwardGlyph({super.key, this.color = C.inkSoft, this.size = 24});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) =>
      Transform.flip(flipX: true, child: ChartIcon(ChartGlyph.back, color: color, size: size));
}

/// A full-width tappable row on paper: label, optional value, chevron.
class LinkRow extends StatelessWidget {
  const LinkRow({super.key, required this.label, required this.onTap, this.value});
  final String label;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Row(
              children: [
                Expanded(child: Text(label, style: T.heading)),
                if (value != null) ...[
                  Text(value!, style: T.label),
                  const SizedBox(width: S.x2),
                ],
                const ForwardGlyph(),
              ],
            ),
          ),
        ),
      );
}

/// A row of 0–3 pawprints: earned ones in [color], the rest as faint marks
/// (the count is also in the Semantics label, so colour is never alone).
class PawRow extends StatelessWidget {
  const PawRow({super.key, required this.paws, this.size = 16, this.color = C.ink, this.showEmpty = true});
  final int paws;
  final double size;
  final Color color;
  final bool showEmpty;

  @override
  Widget build(BuildContext context) => Semantics(
        label: paws == 1 ? '1 pawprint' : '$paws pawprints',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              if (i < paws || showEmpty)
                ChartIcon(ChartGlyph.paw, size: size, color: i < paws ? color : C.ink.withValues(alpha: 0.15)),
          ],
        ),
      );
}
