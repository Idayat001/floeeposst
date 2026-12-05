// Trail Diary (GDD §4.10): a ruled diary page of left-aligned rows.
import 'package:flutter/material.dart';

import '../data/levels.dart';
import '../data/routes.dart';
import '../state/progress.dart';
import '../ui/tokens.dart';
import '../ui/widgets/paper.dart';

class DiaryScreen extends StatelessWidget {
  const DiaryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final m = S.margin(context);
    return PaperScaffold(
      title: 'Trail Diary',
      child: ListenableBuilder(
        listenable: Progress.instance,
        builder: (context, _) {
          final p = Progress.instance;
          final repo = LevelRepo.isLoaded ? LevelRepo.instance : null;
          final total = repo?.count ?? Progress.campaignCount;
          final atPar = repo == null ? 0 : repo.all.where((l) => (p.best(l.id)?.paws ?? 0) >= 3).length;
          final st = p.stats;
          return ListView(
            padding: EdgeInsets.fromLTRB(m, S.x2, m, S.x8),
            children: [
              _Row('Floes delivered', '${p.deliveredCount} / $total'),
              _Row('Pawprints', '${p.totalPaws} / ${total * 3}'),
              for (var r = 0; r < routeInfos.length; r++)
                _Row(
                  routeInfos[r].name,
                  '${p.routePaws(r)} / ${(repo == null || r >= repo.routes.length ? 0 : repo.routes[r].levels.length) * 3}',
                  indent: true,
                ),
              _Row('Slides made', '${st.slides}'),
              _Row('Floes at par', '$atPar'),
              _Row('Daily streak', '${p.streak} / best ${p.streakBest}'),
              _Row('Fish earned', '${st.fishTotal}'),
              _Row('Compass charges used', '${st.compassUsed}'),
            ],
          );
        },
      ),
    );
  }
}

/// One ruled line of the diary.
class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.indent = false});
  final String label;
  final String value;
  final bool indent;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$label: $value',
        excludeSemantics: true,
        child: Container(
          constraints: BoxConstraints(minHeight: indent ? 40 : 52),
          padding: EdgeInsets.only(left: indent ? S.x6 : 0, top: S.x2, bottom: S.x2),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.iceSide, width: 1))),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(label, style: indent ? T.body.copyWith(color: C.inkSoft) : T.heading),
              ),
              const SizedBox(width: S.x3),
              Text(value, style: T.hud.copyWith(color: indent ? C.inkSoft : C.ink, fontSize: indent ? 16 : 18)),
            ],
          ),
        ),
      );
}
