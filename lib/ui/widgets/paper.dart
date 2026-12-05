import 'package:flutter/material.dart';

import '../tokens.dart';
import 'chart_icon.dart';

/// A plain paper screen with a back arrow and title (side screens).
class PaperScaffold extends StatelessWidget {
  const PaperScaffold({super.key, required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final m = S.margin(context);
    return Scaffold(
      backgroundColor: C.paper,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(m - S.x3, S.x2, m, S.x2),
              child: Row(
                children: [
                  BackGlyphButton(onPressed: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: S.x1),
                  Expanded(child: Text(title, style: T.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ?trailing,
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class BackGlyphButton extends StatelessWidget {
  const BackGlyphButton({super.key, required this.onPressed, this.color = C.ink, this.label = 'Back'});
  final VoidCallback onPressed;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkResponse(
          onTap: onPressed,
          radius: 28,
          child: SizedBox.square(dimension: S.minTap, child: Center(child: ChartIcon(ChartGlyph.back, color: color))),
        ),
      );
}

/// Bottom sheet on paper (pause, confirms). [perforated] draws the postal
/// perforation along the top edge (result card).
class PaperSheet extends StatelessWidget {
  const PaperSheet({super.key, required this.child, this.perforated = false});
  final Widget child;
  final bool perforated;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: perforated ? _PerforationPainter() : null,
      child: Container(
        margin: EdgeInsets.only(top: perforated ? 6 : 0),
        decoration: BoxDecoration(
          color: C.paper,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: [BoxShadow(color: C.ink.withValues(alpha: 0.3), offset: const Offset(0, -2), blurRadius: 16)],
        ),
        child: SafeArea(top: false, child: child),
      ),
    );
  }
}

class _PerforationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = C.paper;
    for (var x = 24.0; x < size.width - 24; x += 14) {
      canvas.drawCircle(Offset(x, 6), 4, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Shows a paper confirm dialog; returns true when [confirm] is chosen.
Future<bool> showPaperConfirm(
  BuildContext context, {
  required String title,
  required String body,
  required String cancel,
  required String confirm,
  bool destructive = false,
}) async {
  final r = await showDialog<bool>(
    context: context,
    barrierColor: C.ink.withValues(alpha: 0.45),
    builder: (c) => Dialog(
      backgroundColor: C.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(S.x6, S.x6, S.x4, S.x3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: T.heading),
            const SizedBox(height: S.x3),
            Text(body, style: T.body.copyWith(color: C.inkSoft)),
            const SizedBox(height: S.x4),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: S.x2,
              runSpacing: S.x2,
              children: [
                _DialogButton(label: cancel, onTap: () => Navigator.of(c).pop(false)),
                _DialogButton(
                  label: confirm,
                  filled: true,
                  color: destructive ? C.dusk : C.surveyDeep,
                  onTap: () => Navigator.of(c).pop(true),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return r ?? false;
}

class _DialogButton extends StatelessWidget {
  const _DialogButton({required this.label, required this.onTap, this.filled = false, this.color = C.ink});
  final String label;
  final VoidCallback onTap;
  final bool filled;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: filled ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: S.minTap, minWidth: 64),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: S.x4, vertical: S.x3),
                child: Text(label, style: T.button.copyWith(color: filled ? C.surveyInk : C.ink)),
              ),
            ),
          ),
        ),
      );
}
