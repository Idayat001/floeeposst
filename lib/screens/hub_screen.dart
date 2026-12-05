// The Route Dial (GDD §4.2): a carousel of five route dials.
import 'dart:async';

import 'package:flutter/material.dart';

import '../app.dart';
import '../audio/sfx.dart';
import '../data/levels.dart';
import '../engine/floe.dart';
import '../hub/dial_painters.dart';
import '../hub/dispatch_ribbon.dart';
import '../hub/hub_bars.dart';
import '../hub/route_dial.dart';
import '../state/progress.dart';
import '../state/settings.dart';
import '../ui/tokens.dart';
import '../ui/widgets/chart_paper.dart';

class HubScreen extends StatefulWidget {
  const HubScreen({super.key});

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> with SingleTickerProviderStateMixin {
  late final PageController _pages;
  late final AnimationController _pulseCtrl;
  late final Animation<double> _pulse;
  late int _nextRoute;
  bool _reduce = false;

  String? _toast;
  int _toastSerial = 0;
  Timer? _toastTimer;

  static const _snap = Duration(milliseconds: 320);

  int _routeOfNext() {
    final repo = LevelRepo.instance;
    final id = Progress.instance.nextFloeId.clamp(1, repo.count);
    return repo.routeOf(id).index;
  }

  @override
  void initState() {
    super.initState();
    _nextRoute = _routeOfNext();
    _pages = PageController(initialPage: _nextRoute);
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    _pulse = Tween(begin: 1.0, end: 1.06).animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
    Progress.instance.addListener(_onProgress);
    Settings.instance.addListener(_syncPulse);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void dispose() {
    Progress.instance.removeListener(_onProgress);
    Settings.instance.removeListener(_syncPulse);
    _toastTimer?.cancel();
    _pulseCtrl.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _syncPulse() {
    if (!mounted) return;
    final reduce = Settings.reduceMotionOf(context);
    _reduce = reduce;
    if (reduce) {
      if (_pulseCtrl.isAnimating || _pulseCtrl.value != 0) _pulseCtrl.value = 0;
      _pulseCtrl.stop();
    } else if (!_pulseCtrl.isAnimating) {
      _pulseCtrl.repeat(reverse: true);
    }
  }

  /// When a delivery opens a new route, turn the carousel to it.
  void _onProgress() {
    if (!mounted) return;
    final r = _routeOfNext();
    if (r == _nextRoute) return;
    _nextRoute = r;
    if (!_pages.hasClients || (_pages.page ?? 0).round() == r) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pages.hasClients) return;
      _goTo(r);
    });
  }

  void _goTo(int page) {
    if (_reduce) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(page, duration: _snap, curve: M.curve);
    }
  }

  void _showToast(String text) {
    _toastTimer?.cancel();
    setState(() {
      _toast = text;
      _toastSerial++;
    });
    _toastTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _onNotch(FloeLevel level, NotchState state) {
    if (state == NotchState.closed) {
      Sfx.play(SfxId.refuse);
      Sfx.haptic(Haptic.light);
      _showToast('Deliver floe ${level.id - 1} first.');
      return;
    }
    Sfx.play(SfxId.select);
    Navigator.of(context).pushNamed(Routes.floe, arguments: FloeArgs(level.id));
  }

  void _push(String route, [Object? args]) => Navigator.of(context).pushNamed(route, arguments: args);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.paper,
      body: ChartPaperBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([Progress.instance, Settings.instance]),
            builder: (context, _) => _body(context),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final p = Progress.instance;
    final repo = LevelRepo.instance;
    final statuses = [for (final r in repo.routes) RouteStatus(r, p)];
    final today = DateTime.now();
    final screenH = MediaQuery.sizeOf(context).height;
    final reduce = Settings.reduceMotionOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HubTopBar(
          fish: p.fish,
          compass: p.compass,
          onPennants: () => _push(Routes.pennants),
          onDiary: () => _push(Routes.diary),
          onKennel: () => _push(Routes.kennel),
          onRules: () => _push(Routes.rules, const RulesArgs()),
        ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: PageView.builder(
                  key: const ValueKey('hub-carousel'),
                  controller: _pages,
                  itemCount: statuses.length,
                  onPageChanged: (_) => Sfx.play(SfxId.menu),
                  itemBuilder: (context, i) => AnimatedBuilder(
                    animation: _pages,
                    builder: (context, _) {
                      var delta = 0.0;
                      if (!reduce && _pages.hasClients && _pages.position.haveDimensions) {
                        delta = (_pages.page ?? i.toDouble()) - i;
                      }
                      return _page(statuses[i], delta, screenH, reduce);
                    },
                  ),
                ),
              ),
              Positioned(
                left: S.x6,
                right: S.x6,
                bottom: S.x2,
                child: _ToastView(text: _toast, serial: _toastSerial, reduce: reduce),
              ),
            ],
          ),
        ),
        AnimatedBuilder(
          animation: _pages,
          builder: (context, _) => RouteDots(
            page: _pages.hasClients && _pages.position.haveDimensions
                ? (_pages.page ?? _nextRoute.toDouble())
                : _nextRoute.toDouble(),
            reached: [for (final s in statuses) s.reached],
            onTap: _goTo,
          ),
        ),
        DispatchRibbon(
          date: today,
          open: p.dailyOpen,
          streak: p.streak,
          todayPaws: p.dailyDoneOn(today) ? (p.dailyPawsOn(today) ?? 0) : null,
          onOpen: () => _push(Routes.daily),
          onLocked: () => _showToast('Opens after floe 3.'),
        ),
      ],
    );
  }

  Widget _page(RouteStatus status, double delta, double screenH, bool reduce) {
    return LayoutBuilder(
      builder: (context, box) {
        final ideaStyle = T.body.copyWith(color: C.inkSoft);
        final count = status.route.levels.length;
        // Room for up to two lines of the route's idea under the dial; the
        // line is dropped when the dial would otherwise get too small for
        // its 48 dp notches (large text on a small phone).
        final ideaH = MediaQuery.textScalerOf(context).scale(ideaStyle.fontSize!) * ideaStyle.height! * 2 + S.x3;
        var showIdea = true;
        var d = dialDiameterFor(
          width: box.maxWidth,
          height: box.maxHeight - ideaH - S.x2,
          screenHeight: screenH,
          count: count,
        );
        if (d < DialGeometry.minDiameterFor(count)) {
          showIdea = false;
          d = dialDiameterFor(width: box.maxWidth, height: box.maxHeight - S.x2, screenHeight: screenH, count: count);
        }
        return Column(
          children: [
            Expanded(
              child: Center(
                child: Opacity(
                  opacity: (1 - delta.abs() * 0.35).clamp(0.0, 1.0),
                  child: RouteDial(
                    status: status,
                    diameter: d,
                    onNotch: _onNotch,
                    pulse: reduce ? null : _pulse,
                    // The bezel turns like a dial being set as you swipe.
                    turn: delta * 0.9,
                    parallax: delta * 0.6,
                  ),
                ),
              ),
            ),
            if (showIdea)
              Padding(
                padding: const EdgeInsets.fromLTRB(S.x8, 0, S.x8, S.x2),
                child: SizedBox(
                  height: ideaH - S.x3,
                  child: Text(
                    status.route.info.idea,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ideaStyle,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A transient chart note above the page dots ("Deliver floe 4 first.").
class _ToastView extends StatelessWidget {
  const _ToastView({required this.text, required this.serial, required this.reduce});
  final String? text;
  final int serial;
  final bool reduce;

  @override
  Widget build(BuildContext context) {
    final t = text;
    return IgnorePointer(
      child: AnimatedSwitcher(
        duration: reduce ? M.screenReduced : const Duration(milliseconds: 200),
        switchInCurve: M.curve,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: reduce
              ? child
              : SlideTransition(
                  position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(anim),
                  child: child,
                ),
        ),
        child: t == null
            ? const SizedBox.shrink()
            : Center(
                key: ValueKey(serial),
                child: Semantics(
                  liveRegion: true,
                  label: t,
                  excludeSemantics: true,
                  child: Container(
                    key: const ValueKey('hub-toast'),
                    padding: const EdgeInsets.symmetric(horizontal: S.x4, vertical: S.x3),
                    decoration: BoxDecoration(
                      color: C.ink,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(color: C.ink.withValues(alpha: 0.3), offset: const Offset(0, 3), blurRadius: 8),
                      ],
                    ),
                    child: Text(
                      t,
                      textAlign: TextAlign.center,
                      style: T.body.copyWith(color: C.paper, fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
