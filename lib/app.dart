import 'package:flutter/material.dart';

import 'screens/daily_screen.dart';
import 'screens/diary_screen.dart';
import 'screens/floe_screen.dart';
import 'screens/hub_screen.dart';
import 'screens/kennel_screen.dart';
import 'screens/pennants_screen.dart';
import 'screens/primer_screen.dart';
import 'screens/privacy_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/splash_screen.dart';
import 'state/settings.dart';
import 'ui/theme.dart';
import 'ui/tokens.dart';

/// Route names (GDD §5).
class Routes {
  Routes._();
  static const splash = '/';
  static const hub = '/hub';
  static const floe = '/floe'; // FloeArgs
  static const daily = '/daily';
  static const primer = '/primer'; // PrimerArgs (optional)
  static const rules = '/rules'; // RulesArgs (optional)
  static const privacy = '/privacy';
  static const diary = '/diary';
  static const pennants = '/pennants';
  static const kennel = '/kennel';
}

/// Arguments for [Routes.floe]: a campaign floe or a Daily Dispatch round.
class FloeArgs {
  const FloeArgs(this.levelId) : dailyDate = null;

  /// The Daily Dispatch for the local [date].
  const FloeArgs.daily(DateTime date)
      : levelId = -1,
        dailyDate = date;

  /// Campaign floe id 1..60 (-1 for daily).
  final int levelId;
  final DateTime? dailyDate;

  bool get isDaily => dailyDate != null;
}

/// Arguments for [Routes.primer]. The primer always returns to whoever
/// opened it (Navigator.pop), except on first run.
class PrimerArgs {
  const PrimerArgs({this.firstRun = false, this.onlyCard});

  /// First launch (from the splash): when finished, replace with the hub.
  final bool firstRun;

  /// Show only this card id (a route card, pushed by the floe screen before
  /// that route's lesson floe the first time).
  final String? onlyCard;
}

/// Arguments for [Routes.rules] (Station Rules).
class RulesArgs {
  const RulesArgs({this.fromFloe = false});

  /// Opened from Hold the Team: Clear the Rack is hidden so a floe in
  /// progress can't be reset under the player.
  final bool fromFloe;
}

class FloePostApp extends StatelessWidget {
  const FloePostApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Floe Post',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      initialRoute: Routes.splash,
      onGenerateRoute: (s) => _route(s),
    );
  }

  static Route<dynamic> _route(RouteSettings s) {
    Widget page;
    switch (s.name) {
      case Routes.splash:
        page = const SplashScreen();
      case Routes.hub:
        page = const HubScreen();
      case Routes.floe:
        page = FloeScreen(args: s.arguments as FloeArgs);
      case Routes.daily:
        page = const DailyScreen();
      case Routes.primer:
        page = PrimerScreen(args: (s.arguments as PrimerArgs?) ?? const PrimerArgs());
      case Routes.rules:
        page = SettingsScreen(args: (s.arguments as RulesArgs?) ?? const RulesArgs());
      case Routes.privacy:
        page = const PrivacyScreen();
      case Routes.diary:
        page = const DiaryScreen();
      case Routes.pennants:
        page = const PennantsScreen();
      case Routes.kennel:
        page = const KennelScreen();
      default:
        page = const HubScreen();
    }
    return PageRouteBuilder<dynamic>(
      settings: s,
      transitionDuration: M.screen,
      reverseTransitionDuration: M.screen,
      pageBuilder: (c, a, b) => page,
      transitionsBuilder: (c, anim, sec, child) {
        final reduce = Settings.reduceMotionOf(c);
        final curved = CurvedAnimation(parent: anim, curve: M.curve);
        if (reduce) return FadeTransition(opacity: curved, child: child);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(scale: Tween(begin: 0.98, end: 1.0).animate(curved), child: child),
        );
      },
    );
  }
}
