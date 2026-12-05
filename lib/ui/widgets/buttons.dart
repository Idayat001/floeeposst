import 'package:flutter/material.dart';

import '../../audio/sfx.dart';
import '../tokens.dart';
import 'chart_icon.dart';

/// Survey-orange primary action (DESIGN_LANGUAGE §5).
class PrimaryButton extends StatefulWidget {
  const PrimaryButton({super.key, required this.label, required this.onPressed, this.color = C.surveyDeep, this.expand = true});

  final String label;
  final VoidCallback? onPressed;

  /// `C.dusk` for destructive confirms.
  final Color color;
  final bool expand;

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final child = AnimatedScale(
      scale: _down ? 0.97 : 1,
      duration: const Duration(milliseconds: 90),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: S.x6, vertical: S.x3),
        decoration: BoxDecoration(
          color: enabled ? widget.color : C.paperShade,
          borderRadius: BorderRadius.circular(12),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: C.ink.withValues(alpha: 0.25),
                    offset: Offset(0, _down ? 1 : 3),
                    blurRadius: _down ? 3 : 8,
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          widget.label,
          maxLines: 2,
          textAlign: TextAlign.center,
          style: T.button.copyWith(color: enabled ? C.surveyInk : C.inkSoft),
        ),
      ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTap: enabled
            ? () {
                Sfx.play(SfxId.menu);
                widget.onPressed!();
              }
            : null,
        child: widget.expand ? SizedBox(width: double.infinity, child: child) : child,
      ),
    );
  }
}

/// Secondary action: ink text with a chart-annotation underline.
class InkButton extends StatelessWidget {
  const InkButton({super.key, required this.label, required this.onPressed, this.color = C.ink, this.icon});

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onPressed == null
            ? null
            : () {
                Sfx.play(SfxId.menu);
                onPressed!();
              },
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: S.minTap, minWidth: S.minTap),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: S.x3, vertical: S.x2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[icon!, const SizedBox(width: S.x2)],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 2,
                    style: T.button.copyWith(
                      color: color,
                      decoration: TextDecoration.underline,
                      decorationColor: color,
                      decorationThickness: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Chart tick-box toggle with its label to the left.
class ChartToggle extends StatelessWidget {
  const ChartToggle({super.key, required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: () {
          Sfx.play(SfxId.menu);
          onChanged(!value);
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              Expanded(child: Text(label, style: T.heading)),
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: value ? C.ink : Colors.transparent,
                  border: Border.all(color: C.ink, width: 2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: value ? const ChartIcon(ChartGlyph.check, size: 20, color: C.paper) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
