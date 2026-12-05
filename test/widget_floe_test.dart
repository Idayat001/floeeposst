import 'dart:io';

import 'package:floe_post/app.dart';
import 'package:floe_post/audio/sfx.dart';
import 'package:floe_post/data/levels.dart';
import 'package:floe_post/data/routes.dart';
import 'package:floe_post/engine/floe.dart';
import 'package:floe_post/engine/solver.dart';
import 'package:floe_post/game/board_geometry.dart';
import 'package:floe_post/game/board_view.dart';
import 'package:floe_post/game/floe_controller.dart';
import 'package:floe_post/screens/floe_screen.dart';
import 'package:floe_post/state/progress.dart';
import 'package:floe_post/state/settings.dart';
import 'package:floe_post/ui/sprites.dart';
import 'package:floe_post/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pumps in 16 ms frames (idle loops never settle).
Future<void> pumpFor(WidgetTester tester, Duration d) async {
  final end = d.inMilliseconds;
  for (var t = 0; t < end; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> openFloe(WidgetTester tester, FloeArgs args) async {
  tester.view.physicalSize = const Size(1080, 1920);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(),
    home: FloeScreen(args: args),
    onGenerateRoute: (s) => MaterialPageRoute<void>(
      settings: s,
      builder: (_) => Scaffold(body: Text('route ${s.name}')),
    ),
  ));
  await pumpFor(tester, const Duration(milliseconds: 100));
}

Finder get board => find.byType(BoardView);

Future<void> swipe(WidgetTester tester, Offset by) async {
  await tester.drag(board, by);
  await pumpFor(tester, const Duration(milliseconds: 300));
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Sfx.disabled = true;
    Sprites.enabled = false;
    SharedPreferences.setMockInitialValues({});
    await Settings.instance.load();
    LevelRepo.fromJson(File('assets/levels/floes.json').readAsStringSync());
    FloeController.runSolver = (s, cap) async => solve(s, stateLimit: cap);
  });

  setUp(() async {
    Settings.instance.reduceMotion = true;
    Settings.instance.arrowPad = false;
    await Progress.instance.resetAll();
  });

  testWidgets('floe 1: swipe right delivers and shows the result card', (tester) async {
    await openFloe(tester, const FloeArgs(1));
    expect(find.text('Floe 1 · First Delivery'), findsOneWidget);
    expect(find.text('Slides 0 · Par 1'), findsOneWidget);
    expect(find.text(lessonTips['First Delivery']!), findsOneWidget);

    await swipe(tester, const Offset(200, 0));
    expect(find.text('All Mail Delivered'), findsOneWidget);
    expect(find.text('Slides 1 · Par 1'), findsWidgets);
    expect(find.text('Next Floe'), findsOneWidget);
    expect(find.text('Try for Fewer'), findsOneWidget);
    expect(Progress.instance.isDelivered(1), isTrue);
    expect(Progress.instance.best(1)?.paws, 3);
  });

  testWidgets('undo restores the floe and the count', (tester) async {
    await openFloe(tester, const FloeArgs(2));
    expect(find.text('Slides 0 · Par 2'), findsOneWidget);
    await swipe(tester, const Offset(200, 0));
    expect(find.text('Slides 1 · Par 2'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('no parcels left on the ice')), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Undo'));
    await pumpFor(tester, const Duration(milliseconds: 100));
    expect(find.text('Slides 0 · Par 2'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('1 parcel left on the ice')), findsOneWidget);

    // and the floe still plays to a win from there
    await swipe(tester, const Offset(200, 0));
    await swipe(tester, const Offset(0, 200));
    expect(find.text('All Mail Delivered'), findsOneWidget);
  });

  testWidgets('a refused swipe is not counted', (tester) async {
    await openFloe(tester, const FloeArgs(1));
    await swipe(tester, const Offset(-200, 0)); // Pip is at the left edge
    expect(find.text('Slides 0 · Par 1'), findsOneWidget);
    expect(find.text('All Mail Delivered'), findsNothing);
  });

  testWidgets('the arrow pad slides the sled', (tester) async {
    Settings.instance.arrowPad = true;
    await openFloe(tester, const FloeArgs(1));
    expect(find.bySemanticsLabel('Slide right'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Slide right'));
    await pumpFor(tester, const Duration(milliseconds: 300));
    expect(find.text('All Mail Delivered'), findsOneWidget);
  });

  testWidgets('Android back opens Hold the Team; Keep Sliding closes it', (tester) async {
    await openFloe(tester, const FloeArgs(1));
    await tester.binding.handlePopRoute();
    await pumpFor(tester, const Duration(milliseconds: 400));
    expect(find.text('Hold the Team'), findsOneWidget);
    expect(find.text('Keep Sliding'), findsOneWidget);
    expect(find.text('Station Rules'), findsOneWidget);
    expect(find.text('Back to the Dial'), findsOneWidget);

    await tester.tap(find.text('Keep Sliding'));
    await pumpFor(tester, const Duration(milliseconds: 400));
    expect(find.text('Hold the Team'), findsNothing);
    expect(find.text('Floe 1 · First Delivery'), findsOneWidget);
  });

  testWidgets('arrow keys slide on the web', (tester) async {
    await openFloe(tester, const FloeArgs(1));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await pumpFor(tester, const Duration(milliseconds: 300));
    expect(find.text('All Mail Delivered'), findsOneWidget);
  });

  testWidgets('a swipe made while a slide animates is queued', (tester) async {
    Settings.instance.reduceMotion = false;
    await openFloe(tester, const FloeArgs(2));
    await tester.drag(board, const Offset(200, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.drag(board, const Offset(0, 200));
    await pumpFor(tester, const Duration(milliseconds: 1600));
    expect(find.text('All Mail Delivered'), findsOneWidget);
    // the reduce-motion setting is restored in setUp; stop idle loops here
    Settings.instance.reduceMotion = true;
    await pumpFor(tester, const Duration(milliseconds: 100));
  });

  testWidgets('every floe and a Daily Dispatch lay out at 360×640 with 1.3× text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final id in [1, 9, 33, 46, 47, 60]) {
      Settings.instance.arrowPad = id.isEven;
      await openFloe(tester, FloeArgs(id));
      expect(tester.takeException(), isNull, reason: 'floe $id');
      await tester.pumpWidget(const SizedBox());
    }
    await openFloe(tester, FloeArgs.daily(DateTime(2026, 12, 4)));
    expect(find.textContaining('Daily Dispatch · 4 Dec'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('two sleds: tag selects Juno, compass auto-selects and points', (tester) async {
    await openFloe(tester, const FloeArgs(47));
    // a route's lesson floe pushes its Primer card first; close it
    expect(find.text('route ${Routes.primer}'), findsOneWidget);
    Navigator.of(tester.element(find.text('route ${Routes.primer}'))).pop();
    await pumpFor(tester, const Duration(milliseconds: 400));
    expect(find.bySemanticsLabel('Pip, driving'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Drive Juno'));
    await pumpFor(tester, const Duration(milliseconds: 50));
    expect(find.bySemanticsLabel('Juno, driving'), findsOneWidget);

    final before = Progress.instance.compass;
    await tester.tap(find.bySemanticsLabel('Compass ($before)'));
    await pumpFor(tester, const Duration(milliseconds: 100));
    expect(Progress.instance.compass, before - 1);
    final level = LevelRepo.instance.byId(47);
    final first = solve(FloeState.start(level)).firstMove!;
    final name = FloeController.sledNames[first.$1];
    expect(find.bySemanticsLabel('$name, driving'), findsOneWidget);
  });

  test('board fits a 7×9 floe on a 360×640 phone with tiles ≥ 40 dp', () {
    // area left for the board between HUD and bar at 360×640
    final g = BoardGeometry.fit(7, 9, const Size(328, 440));
    expect(g.tile, greaterThanOrEqualTo(40));
    final b = g.bounds;
    expect(b.left, greaterThanOrEqualTo(-1));
    expect(b.right, lessThanOrEqualTo(329));
    expect(b.top, greaterThanOrEqualTo(-1));
    expect(b.bottom, lessThanOrEqualTo(441));
  });

  test('controller: undo, restart, slidesCounted and the delivery report', () async {
    final c = FloeController(LevelRepo.instance.byId(2));
    c.swipe(Dir.right);
    expect(c.slides, 1);
    c.undo();
    expect(c.slides, 0);
    expect(c.usedUndoOrRestart, isTrue);
    expect(c.slidesCounted, 1);
    c.swipe(Dir.left); // refused at the edge
    expect(c.slides, 0);
    c.swipe(Dir.right);
    await Future<void>.delayed(Duration.zero);
    c.swipe(Dir.down);
    await Future<void>.delayed(Duration.zero);
    expect(c.won, isTrue);
    expect(c.reward, isNotNull);
    expect(c.slidesCounted, 0, reason: 'reset after a delivery');
    c.dispose();
  });
}
