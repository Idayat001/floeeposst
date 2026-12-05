// End-to-end flow through the real app (routes, splash, primer, hub, floe,
// result, Hold the Team) and a save "reload".

import 'dart:io';

import 'package:floe_post/app.dart';
import 'package:floe_post/audio/sfx.dart';
import 'package:floe_post/data/levels.dart';
import 'package:floe_post/engine/solver.dart';
import 'package:floe_post/game/board_view.dart';
import 'package:floe_post/game/floe_controller.dart';
import 'package:floe_post/state/progress.dart';
import 'package:floe_post/state/settings.dart';
import 'package:floe_post/ui/sprites.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpFor(WidgetTester tester, Duration d) async {
  for (var t = 0; t < d.inMilliseconds; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> closePrimerIfShown(WidgetTester tester) async {
  for (var i = 0; i < 12 && find.text('Got it').evaluate().isEmpty; i++) {
    if (find.text('Next').evaluate().isEmpty) return;
    await tester.tap(find.text('Next'));
    await pumpFor(tester, const Duration(milliseconds: 400));
  }
  if (find.text('Got it').evaluate().isNotEmpty) {
    await tester.tap(find.text('Got it'));
    await pumpFor(tester, const Duration(milliseconds: 500));
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Sfx.disabled = true;
    Sprites.enabled = false;
    SharedPreferences.setMockInitialValues({});
    await Settings.instance.load();
    await Progress.instance.load();
    LevelRepo.fromJson(File('assets/levels/floes.json').readAsStringSync());
    FloeController.runSolver = (s, cap) async => solve(s, stateLimit: cap);
    Settings.instance.reduceMotion = true;
  });

  testWidgets('splash → primer → hub → floe 1 → delivered → floe 2 → dial, and it is saved',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const FloePostApp());
    await pumpFor(tester, const Duration(milliseconds: 2200));

    // First run: the Musher's Primer, then the hub.
    expect(find.text('Got it').evaluate().isNotEmpty || find.text('Next').evaluate().isNotEmpty, isTrue,
        reason: 'first run opens the primer');
    await closePrimerIfShown(tester);
    final floe1 = find.bySemanticsLabel(RegExp(r'^Floe 1, First Delivery\. Next floe'));
    expect(floe1, findsOneWidget);

    // Open floe 1 and deliver it.
    await tester.tap(floe1);
    await pumpFor(tester, const Duration(milliseconds: 600));
    await closePrimerIfShown(tester);
    expect(find.byType(BoardView), findsOneWidget);
    await tester.drag(find.byType(BoardView), const Offset(200, 0));
    await pumpFor(tester, const Duration(milliseconds: 800));
    expect(find.text('All Mail Delivered'), findsOneWidget);
    expect(Progress.instance.isDelivered(1), isTrue);

    // Next floe.
    await tester.tap(find.text('Next Floe'));
    await pumpFor(tester, const Duration(milliseconds: 600));
    await closePrimerIfShown(tester);
    expect(find.textContaining('Floe 2 ·'), findsOneWidget);

    // Back opens Hold the Team; Back to the Dial returns to the hub.
    await tester.binding.handlePopRoute();
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(find.text('Hold the Team'), findsOneWidget);
    await tester.tap(find.text('Back to the Dial'));
    await pumpFor(tester, const Duration(milliseconds: 800));
    expect(find.bySemanticsLabel(RegExp(r'^Floe 2, .*Next floe')), findsOneWidget);

    // "Reload": progress comes back from storage.
    await Progress.instance.load();
    expect(Progress.instance.isDelivered(1), isTrue);
    expect(Progress.instance.best(1)?.paws, 3);
    expect(Progress.instance.fish, greaterThan(0));
  });
}
