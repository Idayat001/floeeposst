import 'package:floe_post/data/levels.dart';
import 'package:floe_post/engine/floe.dart';
import 'package:floe_post/engine/solver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

void main() {
  test('levels load and floe 1 solves at par', () {
    final repo = LevelRepo.fromJson(File('assets/levels/floes.json').readAsStringSync());
    expect(repo.count, 60);
    expect(repo.dailyPool.length, 366);
    final l1 = repo.byId(1);
    final r = solve(FloeState.start(l1));
    expect(r.par, l1.par);
  });
}
