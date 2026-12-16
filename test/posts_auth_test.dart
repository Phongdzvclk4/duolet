import 'package:couple_app/features/local/application/local_session_controller.dart';
import 'package:couple_app/features/local/data/local_store.dart';
import 'package:couple_app/features/local/models/local_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_local_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Post ownership, matching, reactions, reply, revoke and v1 migration',
    () async {
      final store = MemoryLocalStore();
      final c = ProviderContainer(
        overrides: [localStoreProvider.overrideWithValue(store)],
      );
      addTearDown(c.dispose);
      await c.read(localSessionProvider.future);
      final api = c.read(localSessionProvider.notifier);
      LocalSession session() => c.read(localSessionProvider).requireValue;
      await expectLater(api.createInvite(), throwsA(isA<LocalFailure>()));
      await expectLater(
        api.login('an@annrh.local', 'bad'),
        throwsA(isA<LocalFailure>()),
      );
      await api.login('an@annrh.local', 'Annrh123!');
      await api.publish('/personal.jpg', 'an', null);
      expect(session().posts, hasLength(1));
      final invite = await api.createInvite();
      await api.login('binh@annrh.local', 'Annrh123!');
      await api.join(invite);
      expect(
        session().visiblePosts,
        isEmpty,
      ); // Earlier private post isn't shared retroactively.
      final cid = session().activeCouple!.id;
      const place = PostLocation(
        latitude: 21.0285,
        longitude: 105.8542,
        label: 'Hà Nội',
      );
      await api.publish(
        '/story.jpg',
        'binh',
        cid,
        caption: 'Buổi hẹn đầu',
        location: place,
      );
      final id = session().posts.last.id;
      await api.login('an@annrh.local', 'Annrh123!');
      await api.react(id, '❤️');
      await api.reply(id, 'Thương!');
      expect(session().posts.last.reactions['an'], '❤️');
      expect(session().posts.last.caption, 'Buổi hẹn đầu');
      expect(session().posts.last.location?.toJson(), place.toJson());
      expect(session().visibleEvents.last.replyToPost, id);
      await api.react(id, '❤️');
      expect(session().posts.last.reactions, isEmpty);
      await api.login('chi@annrh.local', 'Annrh123!');
      expect(session().visiblePosts, isEmpty);
      await expectLater(api.reply(id, 'No'), throwsA(isA<LocalFailure>()));
      await api.login('an@annrh.local', 'Annrh123!');
      await api.unpair();
      expect(session().visiblePosts.length, 1);
      await expectLater(api.react(id, '❤️'), throwsA(isA<LocalFailure>()));
      await api.systemMatch();
      expect(session().activeCouple!.systemMatched, isTrue);
      final old = session().toJson()..['version'] = 1;
      old.remove('profiles');
      old.remove('posts');
      old.remove('loggedIn');
      final migrated = LocalSession.fromJson(old);
      expect(migrated.loggedIn, isFalse);
      expect(migrated.posts.length, 1);
    },
  );

  test(
    'New local account stores salted derivation and survives reload',
    () async {
      final store = MemoryLocalStore();
      final c = ProviderContainer(
        overrides: [localStoreProvider.overrideWithValue(store)],
      );
      addTearDown(c.dispose);
      await c.read(localSessionProvider.future);
      final api = c.read(localSessionProvider.notifier);
      await api.register(
        'Lan',
        'lan@example.test',
        'localpass123',
        birthday: '2000-05-20',
        gender: 'female',
      );
      final saved = store.saved.me;
      expect(saved.passwordHash, isNot('localpass123'));
      expect(saved.salt, isNotNull);
      expect(saved.birthday, '2000-05-20');
      expect(saved.gender, 'female');
      await api.editProfile('Lan mới', null);
      expect(c.read(localSessionProvider).requireValue.me.gender, 'female');
      await api.logout();
      await expectLater(
        api.login('lan@example.test', 'wrongpass'),
        throwsA(isA<LocalFailure>()),
      );
      await api.login('lan@example.test', 'localpass123');
      expect(c.read(localSessionProvider).requireValue.me.name, 'Lan mới');
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
