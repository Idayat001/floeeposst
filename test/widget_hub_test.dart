import 'dart:io';

import 'package:floe_post/app.dart';
import 'package:floe_post/audio/sfx.dart';
import 'package:floe_post/data/levels.dart';
import 'package:floe_post/screens/hub_screen.dart';
import 'package:floe_post/screens/splash_screen.dart';
import 'package:floe_post/state/progress.dart';
import 'package:floe_post/state/settings.dart';
import 'package:floe_post/ui/sprites.dart';
import 'package:floe_post/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records every named push so tests can check where the hub navigates
/// without building the other phases' screens.
class _Pushes extends NavigatorObserver {
  final List<RouteSettings> pushed = [];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route.settings.name != null) pushed.add(route.settings);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute?.settings.name != null) pushed.add(newRoute!.settings);
  }

  List<String?> get names => [for (final s in pushed) s.name];
}

final _navKey = GlobalKey<NavigatorState>();

Widget _app(Widget home, _Pushes obs) => MaterialApp(
  navigatorKey: _navKey,
  theme: buildTheme(),
  home: home,
  navigatorObservers: [obs],
  onGenerateRoute: (s) => MaterialPageRoute<void>(
    settings: s,
    builder: (_) => Scaffold(body: Text('stub ${s.name}')),
  ),
);

/// Pump in small steps (never pumpAndSettle: the hub may hold loops).
Future<void> _pumpFor(WidgetTester tester, Duration d) async {
  final end = d.inMilliseconds;
  for (var t = 0; t < end; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void _deliver(int from, int to) {
  for (var id = from; id <= to; id++) {
    Progress.instance.recordDelivery(DeliveryReport(levelId: id, slides: 1, par: 1));
  }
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
    Settings.instance.reduceMotion = true;
    await Progress.instance.load();
    await Progress.instance.resetAll();
  });

  Future<_Pushes> pumpHub(WidgetTester tester, {double textScale = 1.3}) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final obs = _Pushes();
    await tester.pumpWidget(_app(const HubScreen(), obs));
    await _pumpFor(tester, const Duration(milliseconds: 100));
    return obs;
  }

  testWidgets('renders at 360x640 with 1.3x text and no overflow', (tester) async {
    await pumpHub(tester);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('hub-carousel')), findsOneWidget);
    for (var id = 1; id <= 8; id++) {
      expect(find.byKey(ValueKey('hub-notch-$id')), findsOneWidget, reason: 'route 1 notch $id');
    }
    expect(find.byKey(const ValueKey('hub-tally-0')), findsOneWidget);
    expect(find.text('0 / 24'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      expect(find.byKey(ValueKey('hub-dot-$i')), findsOneWidget);
    }
    // Every notch is at least 48 dp and fully on screen.
    for (var id = 1; id <= 8; id++) {
      final r = tester.getRect(find.byKey(ValueKey('hub-notch-$id')));
      expect(r.width, greaterThanOrEqualTo(48));
      expect(r.left >= 0 && r.right <= 360 && r.top >= 0 && r.bottom <= 640, isTrue, reason: 'notch $id at $r');
    }
    // Notches don't overlap each other.
    for (var a = 1; a <= 8; a++) {
      for (var b = a + 1; b <= 8; b++) {
        final ra = tester.getRect(find.byKey(ValueKey('hub-notch-$a')));
        final rb = tester.getRect(find.byKey(ValueKey('hub-notch-$b')));
        expect((ra.center - rb.center).distance, greaterThanOrEqualTo(48), reason: 'notches $a and $b');
      }
    }
  });

  testWidgets('largest route (14 notches) fits without overlap at 1.3x', (tester) async {
    _deliver(1, 46); // next floe 47 -> route 5 (14 floes)
    await pumpHub(tester);
    expect(tester.takeException(), isNull);
    final ids = [for (var id = 47; id <= 60; id++) id];
    for (final id in ids) {
      final r = tester.getRect(find.byKey(ValueKey('hub-notch-$id')));
      expect(r.left >= 0 && r.right <= 360 && r.top >= 0 && r.bottom <= 640, isTrue, reason: 'notch $id at $r');
    }
    for (var i = 0; i < ids.length; i++) {
      final a = tester.getCenter(find.byKey(ValueKey('hub-notch-${ids[i]}')));
      final b = tester.getCenter(find.byKey(ValueKey('hub-notch-${ids[(i + 1) % ids.length]}')));
      expect((a - b).distance, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('floe 1 opens the floe; floe 2 is closed with a toast', (tester) async {
    final obs = await pumpHub(tester);
    await tester.tap(find.byKey(const ValueKey('hub-notch-2')));
    await tester.pump();
    await _pumpFor(tester, const Duration(milliseconds: 200));
    expect(find.text('Deliver floe 1 first.'), findsOneWidget);
    expect(obs.names, isNot(contains(Routes.floe)));
    // The toast goes away on its own.
    await _pumpFor(tester, const Duration(milliseconds: 2600));
    expect(find.text('Deliver floe 1 first.'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('hub-notch-1')));
    await tester.pump();
    expect(obs.names.last, Routes.floe);
    expect((obs.pushed.last.arguments as FloeArgs).levelId, 1);
  });

  testWidgets('after a delivery floe 2 opens and the tally counts', (tester) async {
    final obs = await pumpHub(tester);
    Progress.instance.recordDelivery(const DeliveryReport(levelId: 1, slides: 1, par: 1));
    await _pumpFor(tester, const Duration(milliseconds: 100));
    expect(find.text('3 / 24'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hub-notch-2')));
    await tester.pump();
    expect(find.text('Deliver floe 1 first.'), findsNothing);
    expect(obs.names.last, Routes.floe);
    expect((obs.pushed.last.arguments as FloeArgs).levelId, 2);
  });

  testWidgets('Daily Dispatch ribbon is locked before floe 3, then opens', (tester) async {
    final obs = await pumpHub(tester);
    expect(find.text('Opens after floe 3'), findsOneWidget);
    expect(find.byKey(const ValueKey('hub-daily-button')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('hub-ribbon')));
    await _pumpFor(tester, const Duration(milliseconds: 200));
    expect(find.text('Opens after floe 3.'), findsOneWidget);
    expect(obs.names, isNot(contains(Routes.daily)));

    _deliver(1, 3);
    await _pumpFor(tester, const Duration(milliseconds: 100));
    expect(find.text('Opens after floe 3'), findsNothing);
    expect(find.text("Today's floe"), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hub-daily-button')));
    await tester.pump();
    expect(obs.names.last, Routes.daily);
  });

  testWidgets('top buttons navigate', (tester) async {
    final obs = await pumpHub(tester);
    final expected = {
      'hub-pennants': Routes.pennants,
      'hub-diary': Routes.diary,
      'hub-kennel': Routes.kennel,
      'hub-rules': Routes.rules,
    };
    for (final e in expected.entries) {
      await tester.tap(find.byKey(ValueKey(e.key)));
      await tester.pump();
      expect(obs.names.last, e.value, reason: e.key);
      _navKey.currentState!.pop();
      await _pumpFor(tester, const Duration(milliseconds: 1000));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('glyph buttons and counters carry Semantics labels', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpHub(tester);
    for (final l in ['Pennants', 'Trail Diary', 'Kennel', 'Station Rules', '0 fish', '2 compass charges']) {
      expect(find.bySemanticsLabel(l), findsOneWidget, reason: l);
    }
    expect(find.bySemanticsLabel(RegExp(r'^Floe 1, First Delivery\. Next floe')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Floe 2\. Closed')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('opens on the route of the next floe; dots turn the carousel', (tester) async {
    _deliver(1, 8);
    await pumpHub(tester);
    expect(find.byKey(const ValueKey('hub-notch-9')), findsOneWidget);
    expect(find.byKey(const ValueKey('hub-notch-1')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('hub-dot-0')));
    await _pumpFor(tester, const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('hub-notch-1')), findsOneWidget);
    // A route not reached shows its "opens after" note.
    await tester.tap(find.byKey(const ValueKey('hub-dot-2')));
    await _pumpFor(tester, const Duration(milliseconds: 400));
    expect(find.text('Opens after Blizzard Post'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hub-notch-21')));
    await _pumpFor(tester, const Duration(milliseconds: 100));
    expect(find.text('Deliver floe 20 first.'), findsOneWidget);
  });

  testWidgets('hub with motion on: pulse runs and nothing throws', (tester) async {
    Settings.instance.reduceMotion = false;
    await pumpHub(tester, textScale: 1.0);
    await _pumpFor(tester, const Duration(milliseconds: 600));
    await tester.drag(find.byKey(const ValueKey('hub-carousel')), const Offset(-200, 0));
    await _pumpFor(tester, const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  group('splash', () {
    Future<_Pushes> pumpSplash(WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final obs = _Pushes();
      await tester.pumpWidget(_app(const SplashScreen(), obs));
      return obs;
    }

    testWidgets('first run goes to the primer after 1.4 s', (tester) async {
      final obs = await pumpSplash(tester);
      expect(find.text('FLOE POST'), findsOneWidget);
      await _pumpFor(tester, const Duration(milliseconds: 1000));
      expect(obs.names, isNot(contains(Routes.primer)));
      await _pumpFor(tester, const Duration(milliseconds: 800));
      expect(obs.names.last, Routes.primer);
      expect((obs.pushed.last.arguments as PrimerArgs).firstRun, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tap skips, with motion on', (tester) async {
      Settings.instance.reduceMotion = false;
      final obs = await pumpSplash(tester);
      await _pumpFor(tester, const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('splash-skip')));
      await tester.pump();
      expect(obs.names.last, Routes.primer);
      await _pumpFor(tester, const Duration(milliseconds: 1600));
      expect(obs.names.where((n) => n == Routes.primer || n == Routes.hub).length, 1);
      expect(tester.takeException(), isNull);
    });
  });
}
