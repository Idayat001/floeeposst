// A pennant flag (GDD §4.11): earned = coloured with its glyph, unearned =
// dashed outline. Also the bunting (three strings of six) for the screen.

import 'package:flutter/material.dart';

import '../state/pennants.dart';
import '../ui/tokens.dart';
import '../ui/widgets/chart_icon.dart';
import 'side_common.dart';

/// Glyph and colour for each pennant (the glyph says what it is for, so
/// colour never carries the meaning alone).
class PennantLook {
  const PennantLook(this.glyph, this.color, {this.numeral});
  final ChartGlyph? glyph;
  final Color color;

  /// Shown instead of a glyph (route pennants carry the route number).
  final String? numeral;

  static PennantLook of(String id) {
    switch (id) {
      case 'first_delivery':
        return const PennantLook(ChartGlyph.stamp, C.surveyDeep);
      case 'route_1':
      case 'route_2':
      case 'route_3':
      case 'route_4':
      case 'route_5':
        return PennantLook(null, C.ink, numeral: id.substring(6));
      case 'par_first':
      case 'paws_60':
      case 'two_paw_all':
      case 'paws_180':
        return const PennantLook(ChartGlyph.paw, C.moss);
      case 'daily_first':
      case 'streak_7':
      case 'streak_30':
        return const PennantLook(ChartGlyph.dateStamp, C.plum);
      case 'steady_paws':
        return const PennantLook(ChartGlyph.check, C.lichen);
      case 'reader_of_ice':
        return const PennantLook(ChartGlyph.compass, C.dusk);
      case 'bridgewright':
        return const PennantLook(ChartGlyph.arrowUp, C.seaSwell);
      case 'long_haul':
        return const PennantLook(ChartGlyph.restart, C.ochre);
      case 'kennel_proud':
        return const PennantLook(ChartGlyph.kennel, C.surveyDeep);
      default:
        return const PennantLook(ChartGlyph.pennant, C.ink);
    }
  }
}

/// One hanging pennant: a downward triangle from its top edge.
class PennantFlag extends StatelessWidget {
  const PennantFlag({super.key, required this.pennant, required this.earned, this.width = 44});
  final Pennant pennant;
  final bool earned;
  final double width;

  @override
  Widget build(BuildContext context) {
    final look = PennantLook.of(pennant.id);
    final h = width * 1.1;
    final g = width * 0.42;
    return SizedBox(
      width: width,
      height: h,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _FlagPainter(earned: earned, color: look.color))),
          if (earned)
            Positioned(
              left: (width - g) / 2,
              top: h * 0.12,
              width: g,
              height: g,
              child: look.numeral != null
                  ? FittedBox(
                      child: Text(look.numeral!, style: T.stencil.copyWith(color: C.paper, height: 1)),
                    )
                  : ChartIcon(look.glyph!, size: g, color: C.paper),
            ),
        ],
      ),
    );
  }
}

class _FlagPainter extends CustomPainter {
  _FlagPainter({required this.earned, required this.color});
  final bool earned;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(1, 1)
      ..lineTo(size.width - 1, 1)
      ..lineTo(size.width / 2, size.height - 1)
      ..close();
    if (earned) {
      canvas.drawPath(path.shift(const Offset(0, 2)),
          Paint()
            ..color = C.ink.withValues(alpha: 0.2)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
      canvas.drawPath(path, Paint()..color = color);
    } else {
      drawDashedPath(
        canvas,
        path,
        Paint()
          ..color = C.inkSoft
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
        dash: 4,
        gap: 3,
      );
    }
  }

  @override
  bool shouldRepaint(_FlagPainter old) => old.earned != earned || old.color != color;
}

/// The string the pennants hang from: a gentle sag across the width.
class BuntingString extends CustomPainter {
  BuntingString({this.sag = 14});

  /// Depth of the sag at the middle, below y = 2.
  final double sag;

  /// Height of the string at [t] (0..1 across the width).
  static double yAt(double t, double sag) => 2 + 4 * t * (1 - t) * sag;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(0, 2)
        ..quadraticBezierTo(size.width / 2, 2 + 2 * sag, size.width, 2),
      Paint()
        ..color = C.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(BuntingString old) => old.sag != sag;
}
