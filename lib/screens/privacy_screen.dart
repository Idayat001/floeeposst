// Privacy Policy (GDD §4.8), from the game-make IN_APP_PRIVACY template.
// No names, emails or URLs: builds on phones can't be updated.
import 'package:flutter/material.dart';

import '../ui/tokens.dart';
import '../ui/widgets/paper.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const savedData = 'the floes you have delivered with your best slides and pawprints, your fish, '
      'compass charges, Daily Dispatch results and streak, pennants, Kennel items, the Musher\'s Primer '
      'cards you have seen, and your Station Rules choices';

  @override
  Widget build(BuildContext context) {
    final m = S.margin(context);
    Widget h(String t) => Padding(
          padding: const EdgeInsets.only(top: S.x6, bottom: S.x2),
          child: Semantics(header: true, child: Text(t, style: T.heading)),
        );
    Widget p(String t) => Text(t, style: T.body);
    Widget bullet(String t) => Padding(
          padding: const EdgeInsets.only(bottom: S.x1),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 9, right: S.x3),
                child: SizedBox.square(dimension: 6, child: DecoratedBox(decoration: BoxDecoration(color: C.ink, shape: BoxShape.circle))),
              ),
              Expanded(child: Text(t, style: T.body)),
            ],
          ),
        );
    return PaperScaffold(
      title: 'Privacy Policy',
      child: Scrollbar(
        child: ListView(
          padding: EdgeInsets.fromLTRB(m, S.x2, m, S.x8),
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  p('Floe Post does not collect, store or share any personal information.'),
                  const SizedBox(height: S.x3),
                  bullet('No data is collected from you or your device.'),
                  bullet('No account or sign-in is needed.'),
                  bullet('No analytics or tracking.'),
                  bullet('No device permissions are requested.'),
                  h('What stays on your device'),
                  p('Your progress is saved only on this device: $savedData. It never leaves your phone.'),
                  h('Deleting your data'),
                  p('Use Station Rules → Clear the Rack, clear the app\'s data in your phone\'s settings, '
                      'or uninstall the game.'),
                  h('Children'),
                  p('The game is not directed at children under 13 and collects no data from anyone.'),
                  h('Questions or support'),
                  p('Please use the developer contact details shown on this game\'s Google Play store listing.'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
