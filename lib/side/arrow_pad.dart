import 'package:flutter/material.dart';

import '../engine/floe.dart';
import '../ui/tokens.dart';
import '../ui/widgets/chart_icon.dart';

/// A compact 4-way pad (Station Rules → Arrow pad) for the primer mini-floes.
class MiniArrowPad extends StatelessWidget {
  const MiniArrowPad({super.key, required this.onDir, this.enabled = true});

  final ValueChanged<Dir> onDir;
  final bool enabled;

  Widget _btn(Dir d) {
    const turns = {Dir.up: 0, Dir.right: 1, Dir.down: 2, Dir.left: 3};
    final name = d.name;
    return Semantics(
      button: true,
      enabled: enabled,
      label: 'Slide $name',
      excludeSemantics: true,
      child: InkResponse(
        onTap: enabled ? () => onDir(d) : null,
        radius: 26,
        child: Container(
          width: S.minTap,
          height: S.minTap,
          decoration: BoxDecoration(
            color: C.paperShade,
            shape: BoxShape.circle,
            border: Border.all(color: C.ink.withValues(alpha: 0.35), width: 1),
          ),
          alignment: Alignment.center,
          child: RotatedBox(
            quarterTurns: turns[d]!,
            child: ChartIcon(ChartGlyph.arrowUp, size: 22, color: enabled ? C.ink : C.inkSoft),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _btn(Dir.left),
          const SizedBox(width: S.x2),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [_btn(Dir.up), const SizedBox(height: S.x1), _btn(Dir.down)],
          ),
          const SizedBox(width: S.x2),
          _btn(Dir.right),
        ],
      );
}
