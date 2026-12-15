import '../../local/models/local_session.dart';

class LocalStreak {
  const LocalStreak(this.count, this.todayMembers);
  final int count;
  final Set<String> todayMembers;

  /// Count complete consecutive calendar days. Today may still be in progress;
  /// a missing yesterday resets the effective streak immediately after midnight.
  factory LocalStreak.calculate(LocalSession session, DateTime utc) {
    final couple = session.activeCouple;
    if (couple == null) return const LocalStreak(0, {});
    if (session.serverStreakCount != null) {
      final today = demoDay(utc, 0).toIso8601String().substring(0, 10);
      final yesterday = demoDay(
        utc,
        0,
      ).subtract(const Duration(days: 1)).toIso8601String().substring(0, 10);
      return LocalStreak(
        [today, yesterday].contains(session.serverLastCompleteDay)
            ? session.serverStreakCount!
            : 0,
        session.serverTodayKey == today ? session.serverTodayMembers : {},
      );
    }
    final daily = <DateTime, Set<String>>{};
    for (final event in session.events.where((e) => e.coupleId == couple.id)) {
      if (!couple.members.contains(event.sender)) continue;
      final day = demoDay(event.sentAt, 0);
      (daily[day] ??= {}).add(event.sender);
    }
    final today = demoDay(utc, session.offsetDays);
    bool complete(DateTime date) =>
        couple.members.every((id) => daily[date]?.contains(id) ?? false);
    var cursor = complete(today)
        ? today
        : today.subtract(const Duration(days: 1));
    var count = 0;
    while (complete(cursor)) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return LocalStreak(count, Set.unmodifiable(daily[today] ?? <String>{}));
  }
}
