// The rules-side brain of one visit to a floe (GDD §2.4–2.6, §4.3).
//
// The controller commits every slide to its state stack the moment it is
// made; the [SlideAnimator] only replays it visually. That way pausing,
// backgrounding or undoing mid-animation can never lose or half-apply a
// slide.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../app.dart';
import '../audio/sfx.dart';
import '../data/levels.dart';
import '../engine/floe.dart';
import '../engine/solver.dart';
import '../state/daily.dart';
import '../state/progress.dart';

/// The calm one-line notes that slide in above the bottom bar.
enum FloeNote { none, noWay, reading, tangled, noCharges }

extension FloeNoteText on FloeNote {
  String get text => switch (this) {
        FloeNote.none => '',
        FloeNote.noWay => 'No way through from here — undo a slide or start the floe again.',
        FloeNote.reading => 'Reading the ice…',
        FloeNote.tangled => 'The ice is too tangled to read — try a slide or two first.',
        FloeNote.noCharges => 'No compass charges. Finish a route or a Daily Dispatch to earn one.',
      };
}

/// Plays a committed slide; completes when input may continue.
typedef SlidePlayer = Future<void> Function(SlideResult result);

/// Runs the solver from a state with a state cap, without blocking the UI
/// (see [FloeController.runSolver]).
typedef SolverRunner = Future<SolveResult> Function(FloeState state, int cap);

SolveResult _solveInIsolate((FloeState, int) job) => solve(job.$1, stateLimit: job.$2);

/// Default solver runner: an isolate on native platforms; on the web, after
/// the next frame has been drawn (so "Reading the ice…" is visible first).
Future<SolveResult> defaultSolverRunner(FloeState s, int cap) async {
  if (kIsWeb) {
    await SchedulerBinding.instance.endOfFrame;
    return solve(s, stateLimit: cap);
  }
  return compute(_solveInIsolate, (s, cap));
}

class FloeController extends ChangeNotifier {
  FloeController(this.level, {this.dailyDate})
      : _stack = [FloeState.start(level)],
        _sinks = [0],
        facing = List.filled(level.sledCount, Dir.down);

  /// Resolves a campaign floe or today's Daily Dispatch floe.
  factory FloeController.forArgs(FloeArgs args) => FloeController(levelFor(args), dailyDate: args.dailyDate);

  static FloeLevel levelFor(FloeArgs args) {
    final repo = LevelRepo.instance;
    final date = args.dailyDate;
    if (date != null) {
      final pool = repo.dailyPool;
      return pool[Dispatch.poolIndex(date, Progress.instance.reachedRoute, pool.length)];
    }
    return repo.byId(args.levelId);
  }

  /// Solver state cap (GDD §2.5).
  static const int solverCap = 60000;

  /// Cap for the after-each-slide "no way through" check. On the web the
  /// solver shares the UI thread, so it gets a smaller budget there (a
  /// capped search shows nothing, exactly like the full cap would).
  static int get backgroundCap => kIsWeb ? 12000 : solverCap;
  static const List<String> sledNames = ['Pip', 'Juno'];

  /// Swappable for tests (e.g. a synchronous `solve`).
  static SolverRunner runSolver = defaultSolverRunner;

  final FloeLevel level;

  /// Set for the Daily Dispatch.
  final DateTime? dailyDate;
  bool get isDaily => dailyDate != null;

  final List<FloeState> _stack;

  /// Blocks sunk by each slide on the stack (index-aligned with [_stack]).
  final List<int> _sinks;

  /// Which way each sled faces (for its sprite).
  final List<Dir> facing;

  /// Set by the screen: plays a slide visually.
  SlidePlayer? player;

  /// Set by the screen: completes the playing slide at once.
  VoidCallback? finishAnimation;

  /// Set by the screen: a refused swipe (sled jiggles).
  void Function(int sled)? onRefuse;

  FloeState get state => _stack.last;
  FloeState get start => _stack.first;

  /// Slides on the current line of play (undo lowers it).
  int get slides => _stack.length - 1;

  /// Every counted slide since the last delivery, undone ones included.
  int slidesCounted = 0;

  int selected = 0;
  Dir? _queued;
  Dir? get queued => _queued;

  bool usedCompass = false;
  bool usedUndoOrRestart = false;

  /// Blocks sunk on the current line of play.
  int get bridges => _sinks.fold(0, (a, b) => a + b);

  /// Compass hint: (sled, direction) until the next swipe.
  (int, Dir)? hint;

  FloeNote note = FloeNote.none;

  /// True while a slide is being animated (swipes are queued).
  bool busy = false;

  bool _compassBusy = false;
  bool get readingIce => _compassBusy;

  /// The slide most recently committed.
  SlideResult? lastSlide;

  /// Set when the floe is delivered.
  DeliveryReward? reward;

  /// Daily Dispatch: the day was already delivered before this run.
  bool alreadyDeliveredToday = false;

  bool get won => state.isWon;

  /// Win reached and its slide finished animating: show the result card.
  bool get showResult => won && !busy && reward != null;

  bool get isLesson => level.tutorial;

  /// Lesson ghost arrow: the first slide of the baked solution.
  (int, Dir)? get ghostMove {
    if (!level.tutorial || slides > 0 || hint != null || won) return null;
    final m = level.solutionMoves();
    return m.isEmpty ? null : m.first;
  }

  int _serial = 0;
  bool _disposed = false;
  final Map<String, SolveStatus> _cache = {};

  // ---------------------------------------------------------------- input

  /// Swipes the selected sled. While a slide animates, one swipe is queued.
  void swipe(Dir d) {
    if (_disposed || won) return;
    if (busy) {
      _queued = d;
      return;
    }
    final r = slide(state, selected, d);
    if (r == null) {
      _clearTransientNote();
      Sfx.play(SfxId.refuse);
      Sfx.haptic(Haptic.light);
      onRefuse?.call(selected);
      notifyListeners();
      return;
    }
    _commit(r);
  }

  Future<void> _commit(SlideResult r) async {
    final serial = ++_serial;
    _stack.add(r.state);
    _sinks.add(r.events.where((e) => e.kind == SlideEventKind.sink).length);
    slidesCounted++;
    facing[r.sled] = r.dir;
    hint = null;
    note = FloeNote.none;
    lastSlide = r;
    if (r.state.isWon) {
      _queued = null;
      _recordWin();
    }
    busy = true;
    Sfx.play(SfxId.slide);
    Sfx.haptic(Haptic.light);
    // Start the animation before listeners repaint, so the board never
    // flashes the end state first.
    final playing = player?.call(r);
    notifyListeners();
    if (playing != null) await playing;
    if (_disposed || serial != _serial) return;
    busy = false;
    if (won) {
      Sfx.play(SfxId.win);
      Sfx.haptic(Haptic.success);
      notifyListeners();
      return;
    }
    notifyListeners();
    final q = _queued;
    _queued = null;
    if (q != null) {
      swipe(q);
      return;
    }
    _checkStuck();
  }

  void _recordWin() {
    final date = dailyDate;
    alreadyDeliveredToday = date != null && Progress.instance.dailyDoneOn(date);
    reward = Progress.instance.recordDelivery(DeliveryReport(
      levelId: level.id,
      slides: slides,
      par: level.par,
      dailyDate: date,
      usedCompass: usedCompass,
      usedUndoOrRestart: usedUndoOrRestart,
      bridges: bridges,
      slidesCounted: slidesCounted,
    ));
    slidesCounted = 0;
  }

  /// Selects a sled (route 5).
  void select(int sled) {
    if (sled < 0 || sled >= level.sledCount || sled == selected) return;
    selected = sled;
    Sfx.play(SfxId.select);
    notifyListeners();
  }

  void toggleSled() => select((selected + 1) % level.sledCount);

  /// Drops the queued swipe (pause sheet opened).
  void dropQueue() => _queued = null;

  /// Steps back one slide.
  void undo() {
    if (_disposed || slides == 0 || won) return;
    _interrupt();
    _stack.removeLast();
    _sinks.removeLast();
    usedUndoOrRestart = true;
    hint = null;
    note = FloeNote.none;
    notifyListeners();
    _checkStuck();
  }

  /// Back to the start of the floe (count 0).
  void restart() {
    if (_disposed || won) return;
    _interrupt();
    if (slides > 0) usedUndoOrRestart = true;
    _resetStack();
    notifyListeners();
  }

  /// A fresh run after a delivery (Try for Fewer).
  void newRun() {
    if (_disposed) return;
    _interrupt();
    _resetStack();
    usedCompass = false;
    usedUndoOrRestart = false;
    slidesCounted = 0;
    reward = null;
    alreadyDeliveredToday = false;
    notifyListeners();
  }

  void _resetStack() {
    _stack.removeRange(1, _stack.length);
    _sinks.removeRange(1, _sinks.length);
    hint = null;
    note = FloeNote.none;
    for (var i = 0; i < facing.length; i++) {
      facing[i] = Dir.down;
    }
  }

  /// Completes any animation and invalidates pending async work.
  void _interrupt() {
    _queued = null;
    _serial++;
    if (busy) {
      finishAnimation?.call();
      busy = false;
    }
  }

  void _clearTransientNote() {
    if (note == FloeNote.tangled || note == FloeNote.noCharges) note = FloeNote.none;
  }

  // ------------------------------------------------------------ the solver

  void _checkStuck() {
    final s = state;
    if (s.isWon) return;
    if (!hasAnyMove(s)) {
      note = FloeNote.noWay;
      notifyListeners();
      return;
    }
    final cached = _cache[s.key];
    if (cached != null) {
      if (cached == SolveStatus.unsolvable) {
        note = FloeNote.noWay;
        notifyListeners();
      }
      return;
    }
    final serial = _serial;
    runSolver(s, backgroundCap).then((res) {
      if (res.status != SolveStatus.tooBig) _cache[s.key] = res.status;
      if (_disposed || serial != _serial || busy) return;
      if (res.status == SolveStatus.unsolvable && note == FloeNote.none) {
        note = FloeNote.noWay;
        notifyListeners();
      }
    }, onError: (Object _) {});
  }

  bool get stuck => note == FloeNote.noWay;

  /// Compass (GDD §2.6): solve from the current state and point the way.
  Future<void> useCompass() async {
    if (_disposed || won || _compassBusy) return;
    _queued = null;
    if (busy) finishAnimation?.call();
    if (Progress.instance.compass <= 0) {
      note = FloeNote.noCharges;
      notifyListeners();
      return;
    }
    final s = state;
    final serial = _serial;
    _compassBusy = true;
    note = FloeNote.reading;
    notifyListeners();
    SolveResult res;
    try {
      res = await runSolver(s, solverCap);
    } catch (_) {
      res = const SolveResult.tooBig();
    }
    _compassBusy = false;
    if (_disposed) return;
    _cache[s.key] = res.status;
    if (serial != _serial || !identical(s, state)) {
      if (note == FloeNote.reading) note = FloeNote.none;
      notifyListeners();
      return;
    }
    switch (res.status) {
      case SolveStatus.solved:
        final first = res.firstMove;
        if (first == null || !Progress.instance.useCompass()) {
          note = first == null ? FloeNote.none : FloeNote.noCharges;
          break;
        }
        usedCompass = true;
        selected = first.$1;
        hint = first;
        _queued = null;
        note = FloeNote.none;
        Sfx.play(SfxId.compass);
      case SolveStatus.unsolvable:
        note = FloeNote.noWay;
      case SolveStatus.tooBig:
        note = FloeNote.tangled;
    }
    notifyListeners();
  }

  // ------------------------------------------------------------- semantics

  /// Board summary for screen readers (GDD §4.3).
  String describe() {
    final s = state;
    final parts = <String>[];
    for (var i = 0; i < s.sleds.length; i++) {
      final cell = s.sleds[i];
      final x = cell % level.w + 1;
      final y = cell ~/ level.w + 1;
      final loads = <String>[];
      for (var ig = 0; ig < 3; ig++) {
        final n = s.carriedBy(i, ig);
        if (n > 0) loads.add('$n ${n == 1 ? 'parcel' : 'parcels'} for igloo ${ig + 1}');
      }
      final carry = loads.isEmpty ? 'carrying no mail' : 'carrying ${loads.join(' and ')}';
      final sel = s.sleds.length > 1 && i == selected ? ' (driving)' : '';
      parts.add('${sledNames[i]}$sel at column $x row $y, $carry');
    }
    final left = s.parcels.length;
    final ice = left == 0 ? 'no parcels left on the ice' : '$left ${left == 1 ? 'parcel' : 'parcels'} left on the ice';
    return '${parts.join('; ')}; $ice.';
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
