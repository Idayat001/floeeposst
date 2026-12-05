// Hold the Team (pause), GDD §4.4: a paper bottom sheet over the dimmed
// floe. Primer and Station Rules are pushed over the sheet and return to it.

import 'package:flutter/material.dart';

import '../app.dart';
import '../ui/tokens.dart';
import '../ui/widgets/buttons.dart';
import '../ui/widgets/paper.dart';

enum HoldAction { keep, restart, dial }

/// Shows the sheet; resolves to what the musher chose (null = closed).
Future<HoldAction?> showHoldTheTeam(BuildContext context) {
  return showModalBottomSheet<HoldAction>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: C.ink.withValues(alpha: 0.45),
    isScrollControlled: true,
    builder: (ctx) => const HoldTheTeamSheet(),
  );
}

class HoldTheTeamSheet extends StatelessWidget {
  const HoldTheTeamSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final m = S.margin(context);
    final nav = Navigator.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
      child: PaperSheet(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(m + S.x1, S.x6, m + S.x1, S.x4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(header: true, child: Text('Hold the Team', style: T.title)),
              const SizedBox(height: S.x6),
              PrimaryButton(label: 'Keep Sliding', onPressed: () => nav.pop(HoldAction.keep)),
              const SizedBox(height: S.x3),
              Wrap(
                spacing: S.x2,
                runSpacing: 0,
                children: [
                  InkButton(label: 'Start Again', onPressed: () => nav.pop(HoldAction.restart)),
                  InkButton(label: "Musher's Primer", onPressed: () => nav.pushNamed(Routes.primer)),
                  InkButton(
                    label: 'Station Rules',
                    onPressed: () => nav.pushNamed(Routes.rules, arguments: const RulesArgs(fromFloe: true)),
                  ),
                ],
              ),
              const SizedBox(height: S.x2),
              Align(
                alignment: Alignment.centerLeft,
                child: InkButton(label: 'Back to the Dial', color: C.inkSoft, onPressed: () => nav.pop(HoldAction.dial)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
