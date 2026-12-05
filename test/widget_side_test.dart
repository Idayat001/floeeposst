// Phase 07: side screens (primer, Station Rules, privacy, Daily Dispatch,
// Trail Diary, Pennants, Kennel).
import 'dart:io';

import 'package:floe_post/app.dart';
import 'package:floe_post/audio/sfx.dart';
import 'package:floe_post/data/levels.dart';
import 'package:floe_post/data/routes.dart';
import 'package:floe_post/engine/floe.dart';
import 'package:floe_post/engine/solver.dart';
import 'package:floe_post/screens/daily_screen.dart';
import 'package:floe_post/screens/diary_screen.dart';
import 'package:floe_post/screens/kennel_screen.dart';
import 'package:floe_post/screens/pennants_screen.dart';
import 'package:floe_post/screens/primer_screen.dart';
import 'package:floe_post/screens/privacy_screen.dart';
import 'package:floe_post/screens/settings_screen.dart';
import 'package:floe_post/side/mini_floe.dart';
import 'package:floe_post/state/progress.dart';
import 'package:floe_post/state/settings.dart';
import 'package:floe_post/ui/sprites.dart';
import 'package:floe_post/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpFor(WidgetTester t, Duration d) async {
  const step = Duration(milliseconds: 16);
  for (var e = Duration.zero; e < d; e += step) {
    await t.pump(step);
  }
}

/// A test app: [home] plus stand-ins for the routes other phases own.
Widget host(Widget home, {double textScale = 1.0}) => MaterialApp(
      theme: buildTheme(),
      home: home,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      onGenerateRoute: (s) {
        Widget page;
        switch (s.name) {
          case Routes.primer:
            page = PrimerScreen(args: (s.arguments as PrimerArgs?) ?? const PrimerArgs());
          case Routes.privacy:
            page = const PrivacyScreen();
          case Routes.floe:
            final a = s.arguments as FloeArgs;
            page = Scaffold(body: Text(a.isDaily ? 'FLOE daily' : 'FLOE ${a.levelId}'));
          default:
            page = const Scaffold(body: Text('HUB STUB'));
        }
        return MaterialPageRoute<dynamic>(settings: s, builder: (_) => page);
      },
    );

void setSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void deliver(int id) {
  final l = LevelRepo.instance.byId(id);
  Progress.instance.recordDelivery(DeliveryReport(levelId: id, slides: l.par, par: l.par));
}

void main() {
  setUpAll(() {
    Sfx.disabled = true;
    Sprites.enabled = false;
    LevelRepo.fromJson(File('assets/levels/floes.json').readAsStringSync());
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Settings.instance.load();
    await Progress.instance.load();
    await Progress.instance.resetAll();
    Settings.instance.reduceMotion = true;
    Settings.instance.arrowPad = false;
  });

  test('every primer card mini-floe is solvable', () {
    for (final c in primerCards) {
      final l = FloeLevel.parse(id: 0, title: c.title, route: 0, rows: c.rows, par: 0);
      expect(l.w, 4, reason: c.id);
      expect(l.h, 4, reason: c.id);
      final r = solve(FloeState.start(l));
      expect(r.isSolved, isTrue, reason: '${c.id} must be solvable');
    }
  });

  testWidgets('each primer mini-floe can be delivered with the arrow pad', (tester) async {
    setSurface(tester);
    Settings.instance.arrowPad = true;
    for (final c in primerCards) {
      final l = FloeLevel.parse(id: 0, title: c.title, route: 0, rows: c.rows, par: 0);
      final moves = solve(FloeState.start(l)).moves;
      await tester.pumpWidget(host(PrimerScreen(key: ValueKey(c.id), args: PrimerArgs(onlyCard: c.id))));
      await tester.pump();
      expect(find.text(c.title), findsOneWidget);
      expect(find.text('Got it'), findsOneWidget, reason: 'onlyCard shows one card');
      for (final (who, d) in moves) {
        if (l.sledCount > 1) {
          await tester.tap(find.text(who == 0 ? 'P · Pip' : 'J · Juno'));
          await tester.pump();
        }
        await tester.tap(find.bySemanticsLabel('Slide ${d.name}'));
        await pumpFor(tester, const Duration(milliseconds: 200));
      }
      expect(find.text('Delivered!'), findsOneWidget, reason: c.id);
      expect(find.text('Start Again'), findsOneWidget);
      await tester.tap(find.text('Start Again'));
      await tester.pump();
      expect(find.text('Delivered!'), findsNothing);
    }
  });

  testWidgets('a mini-floe accepts swipes', (tester) async {
    setSurface(tester);
    await tester.pumpWidget(host(const PrimerScreen(args: PrimerArgs(onlyCard: 'deliver'))));
    await tester.pump();
    // 'deliver' card: S.a1 on row 2 — one swipe right delivers.
    await tester.drag(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is MiniFloePainter), const Offset(120, 0));
    await pumpFor(tester, const Duration(milliseconds: 200));
    expect(find.text('Delivered!'), findsOneWidget);
  });

  testWidgets('first-run primer shows core cards and Got it goes to the hub', (tester) async {
    setSurface(tester);
    await tester.pumpWidget(host(const PrimerScreen(args: PrimerArgs(firstRun: true))));
    await tester.pump();
    final core = primerCards.where((c) => c.route == null).toList();
    for (var i = 0; i < core.length; i++) {
      expect(find.text(core[i].title), findsOneWidget);
      final last = i == core.length - 1;
      await tester.tap(find.text(last ? 'Got it' : 'Next'));
      await pumpFor(tester, const Duration(milliseconds: 1000));
    }
    expect(find.text('HUB STUB'), findsOneWidget);
    expect(find.byType(PrimerScreen), findsNothing);
  });

  testWidgets('first-run primer back goes to the hub', (tester) async {
    setSurface(tester);
    await tester.pumpWidget(host(const PrimerScreen(args: PrimerArgs(firstRun: true))));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Back'));
    await pumpFor(tester, const Duration(milliseconds: 1000));
    expect(find.text('HUB STUB'), findsOneWidget);
  });

  testWidgets('primer from Station Rules pops back', (tester) async {
    setSurface(tester);
    await tester.pumpWidget(host(const SettingsScreen()));
    await tester.tap(find.text("Musher's Primer"));
    await pumpFor(tester, const Duration(milliseconds: 1000));
    expect(find.byType(PrimerScreen), findsOneWidget);
    final cards = PrimerScreen.cardsFor(const PrimerArgs(), Progress.instance.reachedRoute);
    for (var i = 0; i < cards.length - 1; i++) {
      await tester.tap(find.text('Next'));
      await pumpFor(tester, const Duration(milliseconds: 300));
    }
    await tester.tap(find.text('Got it'));
    await pumpFor(tester, const Duration(milliseconds: 1000));
    expect(find.byType(PrimerScreen), findsNothing);
    expect(find.text('Station Rules'), findsOneWidget);
  });

  test('primer card selection', () {
    expect(PrimerScreen.cardsFor(const PrimerArgs(onlyCard: 'thin'), 0).map((c) => c.id), ['thin']);
    expect(PrimerScreen.cardsFor(const PrimerArgs(firstRun: true), 4).length, 4);
    expect(PrimerScreen.cardsFor(const PrimerArgs(), 0).length, 4);
    expect(PrimerScreen.cardsFor(const PrimerArgs(), 2).map((c) => c.id), ['slide', 'deliver', 'paws', 'compass', 'snow', 'thin']);
    expect(PrimerScreen.cardsFor(const PrimerArgs(), 4).length, 8);
  });

  testWidgets('Station Rules toggles persist', (tester) async {
    setSurface(tester);
    await tester.pumpWidget(host(const SettingsScreen()));
    expect(Settings.instance.sound, isTrue);
    await tester.tap(find.text('Sound'));
    await tester.tap(find.text('Vibration'));
    await tester.tap(find.text('Arrow pad'));
    await tester.pump();
    expect(Settings.instance.sound, isFalse);
    expect(Settings.instance.vibrate, isFalse);
    expect(Settings.instance.arrowPad, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('fp.sound'), isFalse);
    expect(prefs.getBool('fp.vibrate'), isFalse);
    expect(prefs.getBool('fp.arrowPad'), isTrue);
    // Reloading reads the saved values back.
    await Settings.instance.load();
    expect(Settings.instance.sound, isFalse);
    expect(Settings.instance.arrowPad, isTrue);
  });

  testWidgets('Reduce Motion reads "On (system)" when the OS forces it', (tester) async {
    setSurface(tester);
    await tester.pumpWidget(MaterialApp(
      home: const SettingsScreen(),
      builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: child!),
    ));
    expect(find.text('On (system)'), findsOneWidget);
  });

  testWidgets('Clear the Rack confirms, clears and goes to the hub', (tester) async {
    setSurface(tester);
    deliver(1);
    deliver(2);
    expect(Progress.instance.isDelivered(1), isTrue);
    await tester.pumpWidget(host(const SettingsScreen()));
    final button = find.text('Clear the Rack');
    await tester.scrollUntilVisible(button, 100, scrollable: find.byType(Scrollable).first);
    // Keep my mail: nothing changes.
    await tester.tap(button);
    await pumpFor(tester, const Duration(milliseconds: 300));
    expect(find.text('Clear the rack?'), findsOneWidget);
    await tester.tap(find.text('Keep my mail'));
    await pumpFor(tester, const Duration(milliseconds: 300));
    expect(Progress.instance.isDelivered(1), isTrue);
    expect(find.text('HUB STUB'), findsNothing);
    // Clear everything.
    await tester.tap(button);
    await pumpFor(tester, const Duration(milliseconds: 300));
    await tester.tap(find.text('Clear everything'));
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(Progress.instance.isDelivered(1), isFalse);
    expect(Progress.instance.deliveredCount, 0);
    expect(find.text('HUB STUB'), findsOneWidget);
    expect(find.byType(SettingsScreen), findsNothing);
  });

  testWidgets('Clear the Rack is hidden from a floe', (tester) async {
    setSurface(tester);
    await tester.pumpWidget(host(const SettingsScreen(args: RulesArgs(fromFloe: true))));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
    await tester.pump();
    expect(find.text('Clear the Rack'), findsNothing);
    expect(find.text('Privacy Policy'), findsOneWidget);
  });

  testWidgets("Daily Dispatch: Today's floe opens the daily floe", (tester) async {
    setSurface(tester);
    deliver(1);
    deliver(2);
    deliver(3);
    await tester.pumpWidget(host(const DailyScreen()));
    final today = DailyScreen.todaysFloe(DateTime.now())!;
    expect(today.id, greaterThanOrEqualTo(LevelRepo.dailyIdBase));
    expect(find.text('${today.w} × ${today.h} floe · Par ${today.par}'), findsOneWidget);
    final go = find.text("Today's floe");
    await tester.scrollUntilVisible(go, 100, scrollable: find.byType(Scrollable).first);
    await tester.tap(go);
    await pumpFor(tester, const Duration(milliseconds: 1000));
    expect(find.text('FLOE daily'), findsOneWidget);
  });

  testWidgets('Kennel shows tabs, previews and a disabled buy when short of fish', (tester) async {
    setSurface(tester);
    await tester.pumpWidget(host(const KennelScreen()));
    await tester.pump();
    expect(find.text('HARNESS'), findsOneWidget);
    expect(find.text('Wearing'), findsWidgets);
    await tester.tap(find.text('Aurora'));
    await tester.pump();
    expect(find.text('Not enough fish yet'), findsOneWidget);
    await tester.tap(find.text('MAILBAG'));
    await tester.pump();
    expect(find.text('Snowfield'), findsOneWidget);
    // Swipe the turntable.
    await tester.drag(find.byType(CustomPaint).first, const Offset(-120, 0));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  group('every side screen renders at 360×640', () {
    final screens = <String, Widget Function()>{
      'primer': () => const PrimerScreen(args: PrimerArgs()),
      'primer first run': () => const PrimerScreen(args: PrimerArgs(firstRun: true)),
      'primer juno': () => const PrimerScreen(args: PrimerArgs(onlyCard: 'juno')),
      'rules': () => const SettingsScreen(),
      'privacy': () => const PrivacyScreen(),
      'daily': () => const DailyScreen(),
      'diary': () => const DiaryScreen(),
      'pennants': () => const PennantsScreen(),
      'kennel': () => const KennelScreen(),
    };
    for (final scale in [1.0, 1.3]) {
      for (final e in screens.entries) {
        testWidgets('${e.key} at ${scale}x text', (tester) async {
          setSurface(tester);
          Settings.instance.arrowPad = true; // the tallest primer layout
          deliver(1);
          deliver(2);
          deliver(3);
          await tester.pumpWidget(host(e.value(), textScale: scale));
          await pumpFor(tester, const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
