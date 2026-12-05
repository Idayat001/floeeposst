// The Station Door (GDD §4.1): logo, a slab of ice glides in and bumps a
// rock, then on to the hub (or the Musher's Primer on the very first run).
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app.dart';
import '../audio/sfx.dart';
import '../data/routes.dart';
import '../hub/station_door.dart';
import '../state/progress.dart';
import '../state/settings.dart';
import '../ui/tokens.dart';
import '../ui/widgets/chart_paper.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  /// Total splash time.
  static const duration = Duration(milliseconds: 1400);
  static const logoAsset = 'assets/images/logo.png';

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _started = false;
  bool _left = false;
  bool _bumped = false;
  Timer? _hold;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: SplashScreen.duration)
      ..addListener(_onTick)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _leave();
      });
    unawaited(Sfx.startMusic());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (kIsWeb) {
      // On the web art arrives over the network: wait for the logo (briefly)
      // so the animation doesn't finish before it appears.
      precacheImage(
        const AssetImage(SplashScreen.logoAsset),
        context,
        onError: (_, _) {},
      ).timeout(const Duration(milliseconds: 900), onTimeout: () {}).whenComplete(_start);
    } else {
      _start();
    }
  }

  void _start() {
    if (!mounted || _left) return;
    if (Settings.reduceMotionOf(context)) {
      // Static settled frame; still the same pause on the door.
      _hold = Timer(SplashScreen.duration, _leave);
      return;
    }
    _ctrl.forward();
  }

  void _onTick() {
    if (!_bumped && _ctrl.value >= 0.62 && !Settings.reduceMotionOf(context)) {
      _bumped = true;
      Sfx.play(SfxId.bump);
      Sfx.haptic(Haptic.light);
    }
  }

  bool get _firstRun => !primerCards.any((c) => Progress.instance.primerSeen(c.id));

  void _leave() {
    if (!mounted || _left) return;
    _left = true;
    final nav = Navigator.of(context);
    if (_firstRun) {
      nav.pushReplacementNamed(Routes.primer, arguments: const PrimerArgs(firstRun: true));
    } else {
      nav.pushReplacementNamed(Routes.hub);
    }
  }

  @override
  void dispose() {
    _hold?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = Settings.reduceMotionOf(context);
    return Scaffold(
      backgroundColor: C.paper,
      body: Semantics(
        button: true,
        label: 'Floe Post. Tap to continue.',
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('splash-skip'),
          behavior: HitTestBehavior.opaque,
          onTap: _leave,
          child: ChartPaperBackground(
            child: SafeArea(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (context, _) {
                  final t = reduce ? 1.0 : _ctrl.value;
                  final logoIn = reduce ? 1.0 : Curves.easeOutCubic.transform((t / 0.3).clamp(0.0, 1.0));
                  return LayoutBuilder(
                    builder: (context, box) {
                      return Column(
                        children: [
                          SizedBox(height: box.maxHeight * 0.12),
                          SizedBox(
                            height: box.maxHeight * 0.24,
                            child: Opacity(
                              opacity: logoIn,
                              child: Transform.translate(
                                offset: Offset(0, (1 - logoIn) * 10),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: S.x8),
                                  child: _Logo(),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: CustomPaint(painter: StationDoorPainter(t), child: const SizedBox.expand()),
                          ),
                          SizedBox(height: box.maxHeight * 0.12),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The logo lockup, or the wordmark in the display face when the image is
/// missing or still loading.
class _Logo extends StatelessWidget {
  const _Logo();

  static const _text = FittedBox(
    fit: BoxFit.scaleDown,
    child: Text('FLOE POST', style: T.display, maxLines: 1),
  );

  @override
  Widget build(BuildContext context) => Image.asset(
    SplashScreen.logoAsset,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
    frameBuilder: (context, child, frame, sync) => frame == null && !sync ? const Center(child: _text) : child,
    errorBuilder: (context, error, stack) => const Center(child: _text),
  );
}
