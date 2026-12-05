// The Floe (gameplay), GDD §4.3–4.5.
//
// FloeController holds the rules state (committed at once), SlideAnimator
// replays each slide, BoardView paints and takes the swipes. This screen
// wires them to the HUD, bottom bar, notes, Hold the Team and the result
// card, and handles Android back, keys and app lifecycle.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../data/levels.dart';
import '../data/routes.dart';
import '../engine/floe.dart';
import '../game/board_painter.dart';
import '../game/board_view.dart';
import '../game/floe_controller.dart';
import '../game/floe_hud.dart';
import '../game/hold_sheet.dart';
import '../game/result_card.dart';
import '../game/slide_animator.dart';
import '../state/progress.dart';
import '../state/settings.dart';
import '../ui/sprites.dart';
import '../ui/tokens.dart';

class FloeScreen extends StatefulWidget {
  const FloeScreen({super.key, required this.args});
  final FloeArgs args;

  @override
  State<FloeScreen> createState() => _FloeScreenState();
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

class _FloeScreenState extends State<FloeScreen> with TickerProviderStateMixin, WidgetsBindingObserver {
  late final FloeController _c;
  late final SlideAnimator _anim;
  late final AnimationController _clock;
  final FocusNode _focus = FocusNode(debugLabel: 'floe');
  bool _reduce = false;
  bool _sheetOpen = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _c = FloeController.forArgs(widget.args);
    _anim = SlideAnimator(this);
    _clock = AnimationController(vsync: this, duration: const Duration(seconds: 12));
    _c.player = (r) => _anim.play(r, reduce: _reduce);
    _c.finishAnimation = _anim.finishNow;
    _c.onRefuse = _anim.jiggle;
    _anim.syncIdle(_c.state);
    _c.addListener(_onChange);
    Settings.instance.addListener(_onSettings);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybePrimer());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  void _onSettings() {
    if (!mounted) return;
    _syncMotion();
    setState(() {});
  }

  void _syncMotion() {
    _reduce = Settings.reduceMotionOf(context);
    if (_reduce) {
      if (_clock.isAnimating) _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  void _onChange() {
    if (!_c.busy) _anim.syncIdle(_c.state);
    if (mounted) setState(() {});
  }

  /// Before a route's lesson floe, the first time: its Primer card.
  void _maybePrimer() {
    if (!mounted || !_c.level.tutorial || _c.isDaily) return;
    PrimerCard? card;
    for (final p in primerCards) {
      if (p.route != null && p.route == _c.level.route) card = p;
    }
    if (card == null || Progress.instance.primerSeen(card.id)) return;
    Progress.instance.markPrimerSeen(card.id);
    Navigator.of(context).pushNamed(Routes.primer, arguments: PrimerArgs(onlyCard: card.id));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _anim.finishNow();
      _c.dropQueue();
      if (!_c.won && !_leaving && (ModalRoute.of(context)?.isCurrent ?? false)) _openSheet();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Settings.instance.removeListener(_onSettings);
    _c.removeListener(_onChange);
    _c.player = null;
    _c.finishAnimation = null;
    _c.dispose();
    _anim.dispose();
    _clock.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------- actions

  Future<void> _openSheet() async {
    if (_sheetOpen || _c.showResult) return;
    _anim.finishNow();
    _c.dropQueue();
    _sheetOpen = true;
    final action = await showHoldTheTeam(context);
    _sheetOpen = false;
    if (!mounted) return;
    switch (action) {
      case HoldAction.restart:
        _c.restart();
      case HoldAction.dial:
        _backToDial();
      case HoldAction.keep:
      case null:
        break;
    }
    _focus.requestFocus();
  }

  void _backToDial() {
    if (_leaving) return;
    _leaving = true;
    Navigator.of(context).pushNamedAndRemoveUntil(Routes.hub, (_) => false);
  }

  void _next() {
    final next = LevelRepo.instance.next(_c.level.id);
    if (next == null) return _backToDial();
    _leaving = true;
    Navigator.of(context).pushReplacementNamed(Routes.floe, arguments: FloeArgs(next.id));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    Dir? d;
    if (k == LogicalKeyboardKey.arrowUp) d = Dir.up;
    if (k == LogicalKeyboardKey.arrowDown) d = Dir.down;
    if (k == LogicalKeyboardKey.arrowLeft) d = Dir.left;
    if (k == LogicalKeyboardKey.arrowRight) d = Dir.right;
    if (d != null) {
      if (!_c.showResult) _c.swipe(d);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.tab && _c.level.sledCount > 1 && !_c.showResult) {
      _c.toggleSled();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.escape && !_c.showResult) {
      _openSheet();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  String get _title {
    final date = _c.dailyDate;
    if (date != null) return 'Daily Dispatch · ${date.day} ${_months[date.month - 1]}';
    return 'Floe ${_c.level.id} · ${_c.level.title}';
  }

  // --------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final level = _c.level;
    final tip = level.tutorial ? lessonTips[level.title] : null;
    final pad = Settings.instance.arrowPad;
    final showResult = _c.showResult;
    final aurora = level.route == 4 && !_c.isDaily;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_c.showResult) {
          _backToDial();
        } else {
          _openSheet();
        }
      },
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          backgroundColor: C.sea,
          body: Stack(
            children: [
              Positioned.fill(child: _Backdrop(clock: _clock, aurora: aurora)),
              SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FloeHud(title: _title, slides: _c.slides, par: level.par, onBack: _openSheet),
                    if (tip != null) LessonTip(tip),
                    Expanded(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(S.margin(context), S.x3, S.margin(context), S.x2),
                              child: BoardView(
                                controller: _c,
                                animator: _anim,
                                clock: _clock,
                                reduceMotion: _reduce,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: S.x2,
                            child: IgnorePointer(
                              ignoring: _c.note == FloeNote.none,
                              child: FloeNoteBanner(note: _c.note, reduceMotion: _reduce),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (pad) ...[
                      ArrowPad(onDir: _c.swipe),
                      const SizedBox(height: S.x1),
                    ],
                    FloeBar(controller: _c, reduceMotion: _reduce, onRestart: _c.restart),
                    const SizedBox(height: S.x1),
                  ],
                ),
              ),
              if (showResult) ...[
                Positioned.fill(
                  child: IgnorePointer(
                    child: ColoredBox(color: C.ink.withValues(alpha: 0.18)),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _SlideUp(
                    reduce: _reduce,
                    child: ResultCard(
                      controller: _c,
                      reduceMotion: _reduce,
                      onNext: _next,
                      onTryAgain: () {
                        _c.newRun();
                        _focus.requestFocus();
                      },
                      onDial: _backToDial,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Sea art (or the painted sea) with drifting swell and brash ice.
class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.clock, required this.aurora});
  final Animation<double> clock;
  final bool aurora;

  @override
  Widget build(BuildContext context) {
    final art = Sprites.enabled;
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: SeaPainter(clock: kAlwaysDismissedAnimation, aurora: aurora, paintBase: true)),
          if (art)
            Image.asset(
              aurora ? 'assets/images/bg/aurora.png' : 'assets/images/bg/sea.png',
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (context, e, s) => const SizedBox.shrink(),
            ),
          RepaintBoundary(
            child: CustomPaint(painter: SeaPainter(clock: clock, aurora: aurora, paintBase: false)),
          ),
        ],
      ),
    );
  }
}

/// The result card slides up (320 ms, easeOutCubic) or fades in (reduce).
class _SlideUp extends StatefulWidget {
  const _SlideUp({required this.reduce, required this.child});
  final bool reduce;
  final Widget child;

  @override
  State<_SlideUp> createState() => _SlideUpState();
}

class _SlideUpState extends State<_SlideUp> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.reduce ? 120 : 340),
  )..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: _a, curve: M.curve);
    if (widget.reduce) return FadeTransition(opacity: curved, child: widget.child);
    return SlideTransition(
      position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(curved),
      child: widget.child,
    );
  }
}
