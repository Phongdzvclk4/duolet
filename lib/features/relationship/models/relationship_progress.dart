import '../../local/models/local_session.dart';

class CoupleMilestone {
  const CoupleMilestone(this.id, this.label, this.date);
  final String id, label;
  final DateTime date;
}

/// Inclusive calendar days in UTC+7. Year milestones use real anniversaries,
/// clamping a February 29 anniversary to February 28 in non-leap years.
class RelationshipProgress {
  RelationshipProgress(this.couple, this.today, this.seen, this.userId);
  final LocalCouple couple;
  final DateTime today;
  final Set<String> seen;
  final String userId;
  DateTime get start => demoDay(couple.created, 0);
  int get days =>
      today.isBefore(start) ? 0 : today.difference(start).inDays + 1;
  String receipt(String id) => '$userId|${couple.id}|$id';
  List<CoupleMilestone> get milestones => [
    for (final days in [10, 100, 365, 1000])
      CoupleMilestone(
        'days_$days',
        '$days ngày',
        start.add(Duration(days: days - 1)),
      ),
    for (final years in [5, 6, 7])
      CoupleMilestone('years_$years', '$years năm', _anniversary(years)),
  ];
  DateTime _anniversary(int years) {
    final year = start.year + years;
    final lastDay = DateTime.utc(year, start.month + 1, 0).day;
    return DateTime.utc(
      year,
      start.month,
      start.day > lastDay ? lastDay : start.day,
    );
  }

  List<CoupleMilestone> get unread => milestones
      .where((m) => !m.date.isAfter(today) && !seen.contains(receipt(m.id)))
      .toList();

  static RelationshipProgress? fromSession(LocalSession session, DateTime utc) {
    final couple = session.activeCouple;
    if (!session.loggedIn || couple == null) return null;
    final serverDay = session.serverTodayKey;
    final today = serverDay == null
        ? demoDay(utc, session.offsetDays)
        : DateTime.parse('${serverDay}T00:00:00Z');
    return RelationshipProgress(
      couple,
      today,
      session.anniversarySeen,
      session.selectedId,
    );
  }
}
