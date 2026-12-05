// Exact breadth-first solver for Floe Post. Pure Dart.

import 'dart:collection';

import 'floe.dart';

enum SolveStatus {
  /// A win was found; [SolveResult.moves] is one optimal line.
  solved,

  /// The whole reachable space was searched: no win exists from here.
  unsolvable,

  /// The state limit was hit before an answer (never tell the player
  /// "no way through" for this).
  tooBig,
}

class SolveResult {
  const SolveResult({required this.status, this.moves = const []});
  const SolveResult.unsolvable() : this(status: SolveStatus.unsolvable);
  const SolveResult.tooBig() : this(status: SolveStatus.tooBig);

  final SolveStatus status;
  bool get isSolved => status == SolveStatus.solved;

  /// Fewest slides from the given state to a win (-1 unless solved).
  int get par => isSolved ? moves.length : -1;

  /// One optimal line of play: (sled, dir) pairs.
  final List<(int, Dir)> moves;

  (int, Dir)? get firstMove => moves.isEmpty ? null : moves.first;
}

/// Solves from [start] by breadth-first search over at most [stateLimit]
/// states.
SolveResult solve(FloeState start, {int stateLimit = 60000}) {
  if (start.isWon) return const SolveResult(status: SolveStatus.solved);
  final parent = <String, (String, int, Dir)?>{start.key: null};
  final queue = Queue<FloeState>()..add(start);
  final sledCount = start.sleds.length;
  while (queue.isNotEmpty) {
    final s = queue.removeFirst();
    final sk = s.key;
    for (var who = 0; who < sledCount; who++) {
      for (final d in Dir.values) {
        final r = slide(s, who, d);
        if (r == null) continue;
        final ns = r.state;
        final nk = ns.key;
        if (parent.containsKey(nk)) continue;
        parent[nk] = (sk, who, d);
        if (ns.isWon) {
          final moves = <(int, Dir)>[];
          String? k = nk;
          while (parent[k] != null) {
            final (pk, w, dd) = parent[k]!;
            moves.add((w, dd));
            k = pk;
          }
          return SolveResult(status: SolveStatus.solved, moves: moves.reversed.toList());
        }
        if (parent.length > stateLimit) return const SolveResult.tooBig();
        queue.add(ns);
      }
    }
  }
  return const SolveResult.unsolvable();
}

/// Replays moves from the level start; returns the final state, or null if a
/// move is refused.
FloeState? replay(FloeLevel level, List<(int, Dir)> moves) {
  var s = FloeState.start(level);
  for (final (who, d) in moves) {
    final r = slide(s, who, d);
    if (r == null) return null;
    s = r.state;
  }
  return s;
}
