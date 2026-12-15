import 'package:couple_app/features/local/models/local_session.dart';
import 'package:couple_app/features/relationship/models/relationship_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Calendar day boundary, independent streak and per-user milestone receipts',
    () {
      final couple = LocalCouple(
        id: 'ab',
        members: ['an', 'binh'],
        created: DateTime.utc(2026, 12, 1, 17),
      );
      final session = LocalSession(
        loggedIn: true,
        couples: [couple],
        serverStreakCount: 0,
      );
      final first = RelationshipProgress.fromSession(
        session,
        DateTime.utc(2026, 12, 2, 16, 59),
      )!;
      expect(first.days, 1);
      final tenth = RelationshipProgress.fromSession(
        session,
        DateTime.utc(2026, 12, 10, 17),
      )!;
      expect(tenth.days, 10);
      expect(tenth.unread.single.id, 'days_10');
      final seen = session.copyWith(
        anniversarySeen: {tenth.receipt('days_10')},
      );
      expect(
        RelationshipProgress.fromSession(
          seen,
          DateTime.utc(2026, 12, 10, 17),
        )!.unread,
        isEmpty,
      );
      expect(
        RelationshipProgress.fromSession(
          seen.copyWith(selectedId: 'binh'),
          DateTime.utc(2026, 12, 10, 17),
        )!.unread,
        hasLength(1),
      );
      expect(
        RelationshipProgress.fromSession(
          session.copyWith(couples: []),
          DateTime.now(),
        ),
        isNull,
      );
    },
  );
  test(
    'Leap-day anniversaries are real years; all seven milestones are available',
    () {
      final c = LocalCouple(
        id: 'ab',
        members: ['an', 'binh'],
        created: DateTime.utc(2020, 2, 29),
      );
      final p = RelationshipProgress(c, DateTime.utc(2027, 2, 28), {}, 'an');
      expect(
        p.milestones.where((m) => m.id == 'years_5').single.date,
        DateTime.utc(2025, 2, 28),
      );
      expect(p.unread, hasLength(7));
    },
  );
}
