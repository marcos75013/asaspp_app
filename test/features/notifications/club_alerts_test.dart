import 'package:asaspp_app/core/network/api_client.dart';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/notifications/data/club_alert.dart';
import 'package:asaspp_app/features/notifications/data/club_alert_api.dart';
import 'package:asaspp_app/features/notifications/presentation/cubit/club_alerts_cubit.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Feeds {
  final requestedClubs = <String>[];
  final requestedPaths = <String>[];
  final ids = <int>[1];
  final cancellations = <Map<String, dynamic>>[];
  final replies = <Map<String, dynamic>>[];
  bool messagesUnavailable = false;

  late final client = ApiClient(AuthStorage())
    ..dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          final association = request.headers['X-Association-Id'] as String;
          requestedClubs.add(association);
          requestedPaths.add(request.path);
          final messages = request.path.endsWith('/messages');
          if (messages && messagesUnavailable) {
            handler.reject(DioException(requestOptions: request));
            return;
          }
          final items = [
            for (final id in ids)
              {
                'id': id,
                'title': '$association / $id',
                'startDate': '2099-01-04T18:00:00',
                'createdAt': '2026-11-29T12:00:00',
              },
            if (request.path.endsWith('/trainings'))
              {'id': 100, 'title': 'Séance passée', 'startDate': '2020-01-01'},
          ];
          handler.resolve(
            Response(
              requestOptions: request,
              data: request.path.endsWith('/cancellations')
                  ? cancellations
                  : request.path.endsWith('/followed/replies')
                  ? replies
                  : messages
                  ? items
                  : {'content': items, 'last': true},
            ),
          );
        },
      ),
    );

  ClubAlertsCubit open({
    int club = 17,
    int member = 6,
    bool carpools = false,
  }) => ClubAlertsCubit(
    api: ClubAlertApi(client, associationId: club),
    memberId: member,
    modules: ['EVENTS', 'CLUB_COMMUNICATION', if (carpools) 'CARPOOLING'],
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('une annulation déjà reçue avant ouverture reste non lue', () async {
    final feeds = _Feeds()
      ..cancellations.add({
        'id': 7,
        'title': 'Covoiturage annulé',
        'body': 'Sortie piscine',
        'createdAt': '2026-11-29T17:00:00Z',
      });
    final cubit = feeds.open(carpools: true);
    addTearDown(cubit.close);
    await cubit.initialize();
    final notice = cubit.state.visible
        .whereType<CarpoolCancellationAlert>()
        .single;
    expect(notice.body, 'Sortie piscine');
    expect(cubit.state.unreadCount, 1);
    await cubit.markRead([notice.key]);
    await cubit.pollPersonalAlerts();
    expect(cubit.state.unreadCount, 0);
  });
  test('signale les nouvelles réponses aux sujets suivis', () async {
    final feeds = _Feeds();
    final cubit = feeds.open();
    addTearDown(cubit.close);
    await cubit.initialize();
    feeds.replies.add({
      'id': 42,
      'topicId': 14,
      'title': 'Nouveau sujet',
      'createdAt': '2026-11-29T12:00:00Z',
    });
    final requestsBefore = feeds.requestedClubs.length;
    await cubit.pollPersonalAlerts();
    expect(feeds.requestedClubs.length, requestsBefore + 1);
    final alert = cubit.state.visible.whereType<ForumReplyAlert>().single;
    expect(alert.topicId, 14);
    expect(cubit.state.unreadCount, 1);
    await cubit.markRead([alert.key]);
    await cubit.pollPersonalAlerts();
    expect(cubit.state.unreadCount, 0);
    await cubit.setEnabled(ClubAlertCategory.forumReplies, false);
    final requestsWhenDisabled = feeds.requestedClubs.length;
    await cubit.pollPersonalAlerts();
    expect(feeds.requestedClubs.length, requestsWhenDisabled);
  });
  test(
    'tracks new published items and persists choices per member and club',
    () async {
      await AuthStorage().saveActiveAssociationId(99);
      final feeds = _Feeds();
      final cubit = feeds.open();
      addTearDown(cubit.close);
      await cubit.initialize();
      expect(cubit.state.visible.map((alert) => alert.key).toSet(), {
        'messages:1',
        'events:1',
        'trainings:1',
      });
      expect(cubit.state.unreadCount, 0);
      expect(feeds.requestedClubs.toSet(), {'17'});

      feeds.ids.add(2);
      await cubit.refresh();
      expect(cubit.state.unreadCount, 3);
      await cubit.setEnabled(ClubAlertCategory.trainings, false);
      expect(cubit.state.unreadCount, 2);
      expect(
        cubit.state.visible.any(
          (alert) => alert.category == ClubAlertCategory.trainings,
        ),
        isFalse,
      );
      await cubit.markRead(['messages:2']);
      expect(cubit.state.unreadCount, 1);

      final reopened = feeds.open();
      addTearDown(reopened.close);
      feeds.requestedPaths.clear();
      await reopened.initialize();
      expect(reopened.state.enabled, {
        ClubAlertCategory.carpoolCancellations,
        ClubAlertCategory.messages,
        ClubAlertCategory.forumReplies,
        ClubAlertCategory.events,
      });
      expect(reopened.state.unreadCount, 1);
      expect(feeds.requestedPaths, isNot(contains('/api/mobile/trainings')));

      for (final scope in [(18, 6), (17, 9)]) {
        final other = feeds.open(club: scope.$1, member: scope.$2);
        addTearDown(other.close);
        await other.initialize();
        expect(other.state.enabled, ClubAlertCategory.values.toSet());
        expect(other.state.unreadCount, 0);
        expect(
          other.state.visible.every(
            (alert) => alert.title.startsWith('${scope.$1} / '),
          ),
          isTrue,
        );
      }
    },
  );

  test('keeps successful categories when another feed fails', () async {
    final feeds = _Feeds()..messagesUnavailable = true;
    final cubit = feeds.open();
    addTearDown(cubit.close);
    await cubit.initialize();
    expect(cubit.state.fetchFailed, isTrue);
    expect(cubit.state.visible.map((alert) => alert.key).toSet(), {
      'events:1',
      'trainings:1',
    });

    feeds.messagesUnavailable = false;
    feeds.ids.add(2);
    await cubit.refresh();
    expect(cubit.state.fetchFailed, isFalse);
    expect(cubit.state.visible.length, 6);
    expect(cubit.state.readKeys, contains('messages:2'));
    expect(cubit.state.unreadCount, 2);
  });

  test('dismissals survive refresh and reopening and stay in scope', () async {
    final feeds = _Feeds();
    final cubit = feeds.open();
    addTearDown(cubit.close);
    await cubit.initialize();
    feeds.ids.add(2);
    await cubit.refresh();

    await cubit.dismiss(['messages:2']);
    expect(cubit.state.unreadCount, 2);
    await cubit.refresh();
    expect(
      cubit.state.visible.map((alert) => alert.key),
      isNot(contains('messages:2')),
    );
    expect(cubit.state.visible.map((alert) => alert.key), contains('events:2'));

    await cubit.dismiss(cubit.state.visible.map((alert) => alert.key));
    expect(cubit.state.visible, isEmpty);
    expect(cubit.state.unreadCount, 0);

    final reopened = feeds.open();
    addTearDown(reopened.close);
    await reopened.initialize();
    expect(reopened.state.visible, isEmpty);
    feeds.ids.add(3);
    await reopened.refresh();
    expect(reopened.state.visible.map((alert) => alert.key).toSet(), {
      'messages:3',
      'events:3',
      'trainings:3',
    });
    expect(reopened.state.unreadCount, 3);

    for (final (club, member) in [(18, 6), (17, 9)]) {
      final other = feeds.open(club: club, member: member);
      addTearDown(other.close);
      await other.initialize();
      expect(other.state.visible.length, 9);
    }
  });
}
