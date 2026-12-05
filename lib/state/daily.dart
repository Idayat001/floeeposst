// Daily Dispatch selection (GDD §6.1). Pure logic.
// PHASE 01: final API and formula. Phase 05 owns this file (streak helpers).

class Dispatch {
  Dispatch._();

  static final DateTime epoch = DateTime(2026, 1, 1);

  /// Local calendar date key 'yyyy-mm-dd'.
  static String dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Whole days since 2026-01-01 for the local date of [d] (DST-safe).
  static int dayIndex(DateTime d) {
    final a = DateTime.utc(d.year, d.month, d.day);
    final b = DateTime.utc(epoch.year, epoch.month, epoch.day);
    return a.difference(b).inDays;
  }

  /// Pool index for [date] when the player has reached route
  /// [reachedRoute] (0..4, the highest route whose first floe is open).
  /// Pool entry i comes from route i % 4; route 5 floes never appear.
  /// Same date and same reached route -> same floe on every device.
  static int poolIndex(DateTime date, int reachedRoute, int poolSize) {
    var slot = dayIndex(date) % poolSize;
    if (slot < 0) slot += poolSize;
    final r = slot % 4;
    final maxRoute = reachedRoute.clamp(0, 3);
    if (r > maxRoute) {
      slot = slot - r + maxRoute;
    }
    return slot.clamp(0, poolSize - 1);
  }

  // --- Streak helpers (phase 05) ---

  /// The local calendar date (midnight) of [d].
  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// The calendar day [days] after [d] (negative for before), DST-safe.
  static DateTime addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

  /// The calendar day before [d].
  static DateTime previousDay(DateTime d) => addDays(d, -1);

  /// Parses a [dateKey] back to a local date; null when malformed.
  static DateTime? parseKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  /// Length of the run of consecutive delivered days ending on [date]
  /// (0 when [date] itself is not in [doneKeys]).
  static int runEndingOn(DateTime date, Set<String> doneKeys) {
    var n = 0;
    var d = dateOnly(date);
    while (doneKeys.contains(dateKey(d))) {
      n++;
      d = previousDay(d);
    }
    return n;
  }
}
