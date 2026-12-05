// Replays the prototype's swipe traces (test/fixtures/traces.json, written by
// `python docs/prototype/floe_sim.py trace test/fixtures/traces.json`) in the
// Dart engine and compares every state.
import 'dart:convert';
import 'dart:io';

import 'package:floe_post/engine/floe.dart';
import 'package:floe_post/engine/solver.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> _ints(Object? v) => (v as List).cast<int>();

List<int> _sorted(Iterable<int> v) => v.toList()..sort();

void main() {
  final data = jsonDecode(File('test/fixtures/traces.json').readAsStringSync())
      as Map<String, dynamic>;
  final floes = (data['floes'] as List).cast<Map<String, dynamic>>();

  test('fixture covers lessons, primer cards and every daily dial set', () {
    final names = floes.map((f) => f['name'] as String).toList();
    expect(names.where((n) => n.startsWith('lesson:')).length, 7);
    expect(names.where((n) => n.startsWith('primer:')).length, 8);
    final daily = names.where((n) => n.startsWith('daily:')).toList();
    expect(daily.length, greaterThanOrEqualTo(30));
    expect({for (final n in daily) int.parse(n.substring(6)) % 4}, {0, 1, 2, 3});
  });

  for (final f in floes) {
    final name = f['name'] as String;
    test('trace $name', () {
      final level = FloeLevel.parse(
        id: 0,
        title: name,
        route: 0,
        rows: (f['rows'] as List).cast<String>(),
        par: f['par'] as int,
      );
      // The solver agrees with the prototype's par.
      expect(solve(FloeState.start(level), stateLimit: 400000).par, f['par'],
          reason: '$name par');

      final traces = (f['traces'] as List).cast<List>();
      for (var ti = 0; ti < traces.length; ti++) {
        var s = FloeState.start(level);
        final steps = traces[ti].cast<Map<String, dynamic>>();
        for (var i = 0; i < steps.length; i++) {
          final st = steps[i];
          final who = st['who'] as int;
          final dir = Dir.fromLetter(st['dir'] as String);
          final where = '$name trace $ti swipe $i ($who ${dir.letter})';
          final r = slide(s, who, dir);
          if (st['refused'] == true) {
            expect(r, isNull, reason: '$where should be refused');
            continue;
          }
          expect(r, isNotNull, reason: '$where should be accepted');
          r!;
          expect(r.steps, st['steps'], reason: '$where steps');
          expect(r.delivered, st['delivered'], reason: '$where delivered');
          expect(r.pushed, st['pushed'], reason: '$where pushed');
          expect(r.path, _ints(st['path']), reason: '$where path');
          s = r.state;
          expect(s.isWon, st['won'], reason: '$where won');
          final want = st['state'] as Map<String, dynamic>;
          expect(s.sleds, _ints(want['sleds']), reason: '$where sleds');
          expect(s.carried, _ints(want['carried']), reason: '$where carried');
          final parcels = [
            for (final c in _sorted(s.parcels.keys)) [c, s.parcels[c]]
          ];
          expect(parcels, want['parcels'], reason: '$where parcels');
          expect(_sorted(s.broke), _ints(want['broke']), reason: '$where broke');
          expect(_sorted(s.filled), _ints(want['filled']), reason: '$where filled');
          expect(_sorted(s.blocks), _ints(want['blocks']), reason: '$where blocks');
        }
      }
    });
  }
}
