// The Kennel (GDD §4.12): Pip on a turntable above three tabs of tint-only
// cosmetics bought with earned fish.
import 'package:flutter/material.dart';

import '../audio/sfx.dart';
import '../side/turntable.dart';
import '../state/kennel_catalog.dart';
import '../state/progress.dart';
import '../ui/tokens.dart';
import '../ui/widgets/buttons.dart';
import '../ui/widgets/chart_icon.dart';
import '../ui/widgets/paper.dart';

class KennelScreen extends StatefulWidget {
  const KennelScreen({super.key});

  @override
  State<KennelScreen> createState() => _KennelScreenState();
}

class _KennelScreenState extends State<KennelScreen> {
  KennelSlot _tab = KennelSlot.harness;

  /// Item previewed per slot (starts as what Pip wears).
  final Map<KennelSlot, String> _preview = {};

  String _shown(KennelSlot s) => _preview[s] ?? Progress.instance.worn(s);

  Future<void> _buy(KennelItem item) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: C.ink.withValues(alpha: 0.45),
      builder: (c) => PaperSheet(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(S.x6, S.x6, S.x6, S.x4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Buy ${item.name} for ${item.price} fish?', style: T.heading),
              const SizedBox(height: S.x6),
              Row(
                children: [
                  Expanded(child: Center(child: InkButton(label: 'Not now', onPressed: () => Navigator.of(c).pop(false)))),
                  const SizedBox(width: S.x3),
                  Expanded(child: PrimaryButton(label: 'Buy', onPressed: () => Navigator.of(c).pop(true))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    if (Progress.instance.buy(item.id)) {
      Sfx.play(SfxId.buy);
      Progress.instance.wear(item.id);
      setState(() => _preview.remove(item.slot));
    }
  }

  void _wear(KennelItem item) {
    Sfx.play(SfxId.select);
    Progress.instance.wear(item.id);
    setState(() => _preview.remove(item.slot));
  }

  @override
  Widget build(BuildContext context) {
    final m = S.margin(context);
    return ListenableBuilder(
      listenable: Progress.instance,
      builder: (context, _) {
        final p = Progress.instance;
        final selected = itemById(_shown(_tab));
        return PaperScaffold(
          title: 'Kennel',
          trailing: Semantics(
            label: '${p.fish} fish',
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ChartIcon(ChartGlyph.fish, size: 24),
                const SizedBox(width: S.x1),
                Text('${p.fish}', style: T.hud.copyWith(color: C.ink)),
              ],
            ),
          ),
          child: LayoutBuilder(builder: (context, c) {
            final turnH = (c.maxHeight * 0.34).clamp(120.0, 320.0);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: turnH,
                  child: KennelTurntable(tints: {for (final s in KennelSlot.values) s: itemById(_shown(s)).color}),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: m),
                  child: _Tabs(
                    value: _tab,
                    onChanged: (s) {
                      Sfx.play(SfxId.menu);
                      setState(() => _tab = s);
                    },
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(m, S.x2, m, S.x2),
                    children: [
                      for (final item in itemsFor(_tab))
                        _ItemRow(
                          item: item,
                          selected: item.id == selected.id,
                          owned: p.owns(item.id),
                          worn: p.worn(_tab) == item.id,
                          onTap: () {
                            Sfx.play(SfxId.select);
                            setState(() => _preview[_tab] = item.id);
                          },
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(m, S.x2, m, S.x3),
                  child: _action(p, selected),
                ),
              ],
            );
          }),
        );
      },
    );
  }

  Widget _action(Progress p, KennelItem item) {
    if (p.owns(item.id)) {
      final worn = p.worn(item.slot) == item.id;
      return PrimaryButton(label: worn ? 'Wearing' : 'Wear', onPressed: worn ? null : () => _wear(item));
    }
    if (p.fish < item.price) return const PrimaryButton(label: 'Not enough fish yet', onPressed: null);
    return PrimaryButton(label: 'Buy for ${item.price} fish', onPressed: () => _buy(item));
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.value, required this.onChanged});
  final KennelSlot value;
  final ValueChanged<KennelSlot> onChanged;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (final s in KennelSlot.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: s == value,
                label: s.label,
                excludeSemantics: true,
                child: InkWell(
                  onTap: () => onChanged(s),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: S.minTap),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: s == value ? C.ink : C.paperShade, width: s == value ? 3 : 1),
                      ),
                    ),
                    child: Text(
                      s.label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.label.copyWith(
                        color: s == value ? C.ink : C.inkSoft,
                        fontWeight: s == value ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.selected,
    required this.owned,
    required this.worn,
    required this.onTap,
  });
  final KennelItem item;
  final bool selected;
  final bool owned;
  final bool worn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = worn ? 'Wearing' : (owned ? '' : '${item.price} fish');
    return Semantics(
      button: true,
      selected: selected,
      label: '${item.name}${status.isEmpty ? '' : ', $status'}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: S.x2),
          decoration: BoxDecoration(
            color: selected ? C.paperShade : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: item.color,
                  shape: BoxShape.circle,
                  border: Border.all(color: C.ink, width: 1.5),
                ),
              ),
              const SizedBox(width: S.x3),
              Expanded(child: Text(item.name, style: T.heading.copyWith(fontSize: 18))),
              if (worn)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const ChartIcon(ChartGlyph.check, size: 18, color: C.lichen),
                    const SizedBox(width: S.x1),
                    Text('Wearing', style: T.label.copyWith(color: C.lichen)),
                  ],
                )
              else if (!owned)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${item.price}', style: T.hud.copyWith(color: C.ink, fontSize: 16)),
                    const SizedBox(width: 2),
                    const ChartIcon(ChartGlyph.fish, size: 18),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
