import 'package:flutter/material.dart';

import '../audio/sfx.dart';
import '../ui/tokens.dart';
import '../ui/widgets/buttons.dart';
import '../ui/widgets/chart_icon.dart';
import '../ui/widgets/chart_paper.dart';

/// "4 Dec" (GDD copy sheet).
String shortDate(DateTime d) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${months[d.month - 1]}';
}

/// The Daily Dispatch ribbon fixed at the bottom of the hub: locked
/// (hatched, "Opens after floe 3"), open ("Today's floe") or delivered
/// today (with its pawprints).
class DispatchRibbon extends StatelessWidget {
  const DispatchRibbon({
    super.key,
    required this.date,
    required this.open,
    required this.streak,
    required this.todayPaws,
    required this.onOpen,
    required this.onLocked,
  });

  final DateTime date;
  final bool open;
  final int streak;

  /// Pawprints of today's delivery, or null if not delivered today.
  final int? todayPaws;
  final VoidCallback onOpen;
  final VoidCallback onLocked;

  @override
  Widget build(BuildContext context) {
    final title = 'Daily Dispatch · ${shortDate(date)}';
    final m = S.margin(context);
    final String semantics;
    final Widget trailing;
    if (!open) {
      semantics = 'Daily Dispatch. Opens after floe 3.';
      trailing = const SizedBox.shrink();
    } else if (todayPaws != null) {
      semantics = '$title. Delivered today, $todayPaws ${todayPaws == 1 ? 'pawprint' : 'pawprints'}. Streak $streak.';
      trailing = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            'Delivered today',
            textAlign: TextAlign.end,
            maxLines: 2,
            style: T.button.copyWith(color: C.lichen),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: i < todayPaws!
                      ? const ChartIcon(ChartGlyph.paw, size: 18, color: C.ink)
                      : const Opacity(opacity: 0.25, child: ChartIcon(ChartGlyph.paw, size: 18, color: C.inkSoft)),
                ),
            ],
          ),
        ],
      );
    } else {
      semantics = '$title. Streak $streak.';
      trailing = PrimaryButton(
        key: const ValueKey('hub-daily-button'),
        label: "Today's floe",
        onPressed: onOpen,
        expand: false,
      );
    }

    final Widget body;
    if (!open) {
      body = Row(
        children: [
          const ChartIcon(ChartGlyph.lock, size: 28, color: C.inkSoft),
          const SizedBox(width: S.x3),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Daily Dispatch', style: T.heading.copyWith(color: C.inkSoft), maxLines: 2),
                const SizedBox(height: 2),
                Text('Opens after floe 3', style: T.label.copyWith(color: C.ink), maxLines: 2),
              ],
            ),
          ),
        ],
      );
    } else {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ChartIcon(ChartGlyph.dateStamp, size: 26),
              const SizedBox(width: S.x2),
              Expanded(child: Text(title, style: T.heading, maxLines: 2)),
            ],
          ),
          const SizedBox(height: S.x1),
          Row(
            children: [
              Expanded(child: Text('Streak $streak', style: T.label, maxLines: 2)),
              const SizedBox(width: S.x2),
              // Flexible so a long label wraps (large text) instead of overflowing.
              Flexible(flex: 3, child: trailing),
            ],
          ),
        ],
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(m - S.x2, 0, m - S.x2, S.x2),
      child: Semantics(
        // The button inside keeps its own semantics; the ribbon itself is a
        // button only when tapping it does something different.
        button: !open || todayPaws != null,
        label: semantics,
        excludeSemantics: !open || todayPaws != null,
        child: GestureDetector(
          key: const ValueKey('hub-ribbon'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (!open) {
              Sfx.play(SfxId.refuse);
              onLocked();
            } else {
              Sfx.play(SfxId.menu);
              onOpen();
            }
          },
          child: CustomPaint(
            painter: _RibbonPainter(locked: !open),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 72),
              child: Padding(padding: const EdgeInsets.fromLTRB(S.x6, S.x3, S.x6, S.x3), child: body),
            ),
          ),
        ),
      ),
    );
  }
}

/// A chart ribbon: a band with swallow-tail cuts at both ends.
class _RibbonPainter extends CustomPainter {
  _RibbonPainter({required this.locked});
  final bool locked;

  @override
  void paint(Canvas canvas, Size size) {
    const cut = 12.0;
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w - cut, h / 2)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..lineTo(cut, h / 2)
      ..close();
    canvas.drawPath(
      path.shift(const Offset(0, 3)),
      Paint()
        ..color = C.ink.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(path, Paint()..color = locked ? C.paperShade : C.paper);
    if (locked) {
      canvas.save();
      canvas.clipPath(path);
      paintHatch(canvas, Offset.zero & size, spacing: 7, color: C.ink.withValues(alpha: 0.14));
      canvas.restore();
    }
    final edge = Paint()
      ..color = C.ink
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, edge);
    // Inner stitch line, like a printed ribbon border.
    final stitch = Paint()
      ..color = C.ink.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    for (var x = cut + 10.0; x < w - cut - 10; x += 9) {
      canvas.drawLine(Offset(x, 4), Offset(x + 4, 4), stitch);
      canvas.drawLine(Offset(x, h - 4), Offset(x + 4, h - 4), stitch);
    }
  }

  @override
  bool shouldRepaint(_RibbonPainter old) => old.locked != locked;
}
