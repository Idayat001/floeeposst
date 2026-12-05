// Daily Dispatch (GDD §4.9, §6.1).
import 'package:flutter/material.dart';

import '../app.dart';
import '../data/levels.dart';
import '../engine/floe.dart';
import '../side/side_common.dart';
import '../state/daily.dart';
import '../state/progress.dart';
import '../ui/tokens.dart';
import '../ui/widgets/buttons.dart';
import '../ui/widgets/chart_icon.dart';
import '../ui/widgets/paper.dart';

class DailyScreen extends StatelessWidget {
  const DailyScreen({super.key});

  /// Today's Daily Dispatch floe for the player's reached route, or null
  /// before the levels load.
  static FloeLevel? todaysFloe(DateTime now) {
    if (!LevelRepo.isLoaded) return null;
    final pool = LevelRepo.instance.dailyPool;
    if (pool.isEmpty) return null;
    return pool[Dispatch.poolIndex(now, Progress.instance.reachedRoute, pool.length)];
  }

  @override
  Widget build(BuildContext context) {
    final m = S.margin(context);
    return PaperScaffold(
      title: 'Daily Dispatch',
      child: ListenableBuilder(
        listenable: Progress.instance,
        builder: (context, _) {
          final p = Progress.instance;
          final now = DateTime.now();
          final today = dayOf(now);
          final floe = todaysFloe(now);
          final done = p.dailyDoneOn(today);
          final paws = p.dailyPawsOn(today) ?? 0;
          void open() => Navigator.of(context).pushNamed(Routes.floe, arguments: FloeArgs.daily(DateTime.now()));
          return ListView(
            padding: EdgeInsets.fromLTRB(m, 0, m, S.x6),
            children: [
              Text(longDate(today), style: T.heading),
              const SizedBox(height: S.x1),
              Text('Streak ${p.streak} · Best ${p.streakBest}', style: T.label),
              const SizedBox(height: S.x6),
              _Strip(today: today),
              const SizedBox(height: S.x8),
              if (floe != null)
                Semantics(
                  label: 'Today\'s floe: ${floe.w} by ${floe.h}, par ${floe.par}',
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      const ChartIcon(ChartGlyph.dateStamp, size: 28),
                      const SizedBox(width: S.x3),
                      Expanded(
                        child: Text('${floe.w} × ${floe.h} floe · Par ${floe.par}', style: T.heading),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: S.x4),
              if (!p.dailyOpen) ...[
                Text('Opens after floe 3', style: T.body.copyWith(color: C.inkSoft)),
                const SizedBox(height: S.x3),
                const PrimaryButton(label: "Today's floe", onPressed: null),
              ] else if (done) ...[
                Row(
                  children: [
                    const ChartIcon(ChartGlyph.check, size: 22, color: C.lichen),
                    const SizedBox(width: S.x2),
                    Flexible(child: Text('Delivered today', style: T.heading.copyWith(color: C.lichen))),
                    const SizedBox(width: S.x3),
                    PawRow(paws: paws, size: 18),
                  ],
                ),
                const SizedBox(height: S.x3),
                PrimaryButton(label: 'Try for Fewer', onPressed: open),
              ] else
                PrimaryButton(label: "Today's floe", onPressed: open),
            ],
          );
        },
      ),
    );
  }
}

/// The last 14 days as date tiles (two rows of seven), today last.
class _Strip extends StatelessWidget {
  const _Strip({required this.today});
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final days = [for (var i = 13; i >= 0; i--) DateTime(today.year, today.month, today.day - i)];
    Widget row(List<DateTime> ds) => Row(
          children: [
            for (var i = 0; i < ds.length; i++) ...[
              if (i > 0) const SizedBox(width: S.x1),
              Expanded(child: _DayTile(day: ds[i], isToday: ds[i] == today)),
            ],
          ],
        );
    return Column(
      children: [row(days.sublist(0, 7)), const SizedBox(height: S.x1), row(days.sublist(7))],
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({required this.day, required this.isToday});
  final DateTime day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final paws = Progress.instance.dailyPawsOn(day);
    final label = '${shortDate(day)}, ${paws == null ? 'not delivered' : '$paws pawprint${paws == 1 ? '' : 's'}'}'
        '${isToday ? ', today' : ''}';
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: S.x2, horizontal: 2),
        decoration: BoxDecoration(
          color: paws != null ? C.paperShade : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: isToday ? C.ink : C.ink.withValues(alpha: 0.2), width: isToday ? 2 : 1),
        ),
        child: Column(
          children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(weekdayInitial(day), style: T.label.copyWith(fontSize: 12))),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${day.day}', style: T.stencil.copyWith(fontSize: 18)),
            ),
            const SizedBox(height: 2),
            SizedBox(
              height: 10,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: paws == null ? const SizedBox(width: 10) : PawRow(paws: paws, size: 10, showEmpty: false),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
