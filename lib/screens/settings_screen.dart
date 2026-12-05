// Station Rules (GDD §4.7): toggles, primer/privacy rows and Clear the Rack.
import 'package:flutter/material.dart';

import '../app.dart';
import '../side/side_common.dart';
import '../state/progress.dart';
import '../state/settings.dart';
import '../ui/tokens.dart';
import '../ui/widgets/buttons.dart';
import '../ui/widgets/chart_icon.dart';
import '../ui/widgets/paper.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.args = const RulesArgs()});
  final RulesArgs args;

  Future<void> _clear(BuildContext context) async {
    final ok = await showPaperConfirm(
      context,
      title: 'Clear the rack?',
      body: 'Every delivered floe, pawprint, fish, pennant and Kennel item will be lost.',
      cancel: 'Keep my mail',
      confirm: 'Clear everything',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final nav = Navigator.of(context);
    await Progress.instance.resetAll();
    nav.pushNamedAndRemoveUntil(Routes.hub, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final m = S.margin(context);
    final s = Settings.instance;
    final osReduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    return PaperScaffold(
      title: 'Station Rules',
      child: ListenableBuilder(
        listenable: s,
        builder: (context, _) => ListView(
          padding: EdgeInsets.fromLTRB(m, S.x2, m, S.x6),
          children: [
            ChartToggle(label: 'Sound', value: s.sound, onChanged: (v) => s.sound = v),
            ChartToggle(label: 'Music', value: s.music, onChanged: (v) => s.music = v),
            ChartToggle(label: 'Vibration', value: s.vibrate, onChanged: (v) => s.vibrate = v),
            if (osReduce)
              const _ForcedOnRow(label: 'Reduce Motion', note: 'On (system)')
            else
              ChartToggle(label: 'Reduce Motion', value: s.reduceMotion, onChanged: (v) => s.reduceMotion = v),
            ChartToggle(label: 'Arrow pad', value: s.arrowPad, onChanged: (v) => s.arrowPad = v),
            const SizedBox(height: S.x4),
            const Divider(color: C.paperShade, height: 1, thickness: 1),
            const SizedBox(height: S.x2),
            LinkRow(label: "Musher's Primer", onTap: () => Navigator.of(context).pushNamed(Routes.primer)),
            LinkRow(label: 'Privacy Policy', onTap: () => Navigator.of(context).pushNamed(Routes.privacy)),
            if (!args.fromFloe) ...[
              const SizedBox(height: S.x8),
              PrimaryButton(label: 'Clear the Rack', color: C.dusk, onPressed: () => _clear(context)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Reduce Motion forced on by the OS: shown ticked, reads "On (system)".
class _ForcedOnRow extends StatelessWidget {
  const _ForcedOnRow({required this.label, required this.note});
  final String label;
  final String note;

  @override
  Widget build(BuildContext context) => Semantics(
        toggled: true,
        enabled: false,
        label: '$label, $note',
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              Expanded(child: Text(label, style: T.heading)),
              Text(note, style: T.label),
              const SizedBox(width: S.x2),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: C.inkSoft,
                  border: Border.all(color: C.inkSoft, width: 2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const ChartIcon(ChartGlyph.check, size: 20, color: C.paper),
              ),
            ],
          ),
        ),
      );
}
