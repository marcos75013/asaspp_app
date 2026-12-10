import 'dart:async';

import 'package:asaspp_app/core/network/api_client.dart';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/core/widgets/pulse_service_tile.dart';
import 'package:asaspp_app/features/football/presentation/football_page.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _calls = '/api/mobile/football/convocations';
const _matches = '/api/admin-association/football/matches';
const _tracking = '$_matches/8/tracking';

class _Fixture {
  final storage = AuthStorage();
  late final client = ApiClient(storage);
  final requests = <RequestOptions>[];
  bool enabled = true;
  String role = 'MEMBER';

  Future<void> start(
    WidgetTester tester,
    FutureOr<Object> Function(RequestOptions) request, {
    String location = '/football',
  }) async {
    SharedPreferences.setMockInitialValues({'active_association_id': 1});
    FlutterSecureStorage.setMockInitialValues({});
    await storage.saveSession('recette-token', null);
    client.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          requests.add(options);
          try {
            final result = options.path == '/api/mobile/context'
                ? {
                    'user': {'id': 42},
                    'associations': [
                      {
                        'id': 1,
                        'name': 'Club Foot',
                        'role': role,
                        'modules': [if (enabled) 'FOOTBALL'],
                      },
                      {
                        'id': 2,
                        'name': 'Autre club',
                        'role': 'MEMBER',
                        'modules': ['FOOTBALL'],
                      },
                    ],
                  }
                : await request(options);
            handler.resolve(Response(requestOptions: options, data: result));
          } on DioException catch (error) {
            handler.reject(error);
          } catch (error) {
            handler.reject(DioException(requestOptions: options, error: error));
          }
        },
      ),
    );
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const Text('Accueil')),
        GoRoute(
          path: '/football',
          builder: (_, _) => FootballPage(client: client, storage: storage),
          routes: [
            GoRoute(
              path: 'convocations/:id',
              builder: (_, state) => FootballPage(
                matchId: int.parse(state.pathParameters['id']!),
                client: client,
                storage: storage,
              ),
            ),
            GoRoute(
              path: 'matches/:id',
              builder: (_, state) => FootballPage(
                matchId: int.parse(state.pathParameters['id']!),
                coach: true,
                client: client,
                storage: storage,
              ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  }
}

Map<String, dynamic> _convocation(String response, String opponent) => {
  'matchId': 8,
  'club': 'Club Foot',
  'team': 'Équipe 1',
  'opponent': opponent,
  'kickoff': '2099-01-19T15:00:00',
  'meetingAt': '2099-01-19T14:00:00',
  'location': '9 rue du Stade',
  'meetingPoint': 'Entrée ouest',
  'response': response,
};

Never _fail(RequestOptions request, int status, [Object? data]) =>
    throw DioException.badResponse(
      statusCode: status,
      requestOptions: request,
      response: Response(
        requestOptions: request,
        statusCode: status,
        data: data,
      ),
    );

Future<void> _tap(WidgetTester tester, String label) async {
  final item = find.text(label).last;
  final list = find.byType(ListView);
  if (item.evaluate().isEmpty && list.evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(
      item,
      180,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(item);
  await tester.tap(item);
  await tester.pumpAndSettle();
}

void main() {
  test('the service is enabled only with the FOOTBALL module', () {
    expect(PulseService.football.isAvailable(['QUIZ']), isFalse);
    expect(PulseService.football.isAvailable(['FOOTBALL']), isTrue);
  });

  testWidgets('a disabled club cannot directly open Football', (tester) async {
    final fixture = _Fixture()..enabled = false;
    await fixture.start(
      tester,
      (_) => throw StateError('Unexpected football request'),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Football est indisponible pour ce club.'),
      findsOneWidget,
    );
    expect(
      fixture.requests.every((r) => r.path == '/api/mobile/context'),
      isTrue,
    );
  });

  testWidgets('a member cannot open coach tracking with a direct URL', (
    tester,
  ) async {
    final fixture = _Fixture();
    await fixture.start(tester, (r) {
      expect(r.path, _calls);
      return <Object>[];
    }, location: '/football/matches/8');
    await tester.pumpAndSettle();
    expect(
      find.text('Football est indisponible pour ce club.'),
      findsOneWidget,
    );
    expect(fixture.requests.any((r) => r.path.startsWith(_matches)), isFalse);
  });

  testWidgets(
    'player replies, edits, then returns to the refreshed list after a 404',
    (tester) async {
      final fixture = _Fixture();
      var response = 'PENDING';
      var available = true;
      await fixture.start(tester, (r) {
        expect(r.headers['X-Association-Id'], '1');
        expect(r.headers['Authorization'], 'Bearer recette-token');
        if (r.path == _calls) {
          return [if (available) _convocation(response, 'Nord')];
        }
        expect(r.path, '$_calls/8');
        if (!available) _fail(r, 404);
        if (r.method == 'PUT') response = (r.data as Map)['response'] as String;
        return _convocation(response, 'Nord');
      });
      await tester.pumpAndSettle();
      expect(find.text('1 en attente'), findsOneWidget);
      await _tap(tester, 'Contre Nord');
      expect(find.text('9 rue du Stade'), findsOneWidget);
      expect(find.text('Entrée ouest'), findsOneWidget);
      expect(find.text('19/01/2099 à 15:00'), findsOneWidget);
      await _tap(tester, 'Je serai présent');
      expect(find.text('Présent'), findsOneWidget);
      await _tap(tester, 'Je suis indisponible');
      expect(find.text('Indisponible'), findsOneWidget);
      available = false;
      await _tap(tester, 'Je serai présent');
      expect(find.text('Aucune convocation à venir.'), findsOneWidget);
      expect(find.text('1 en attente'), findsNothing);
      expect(response, 'DECLINED');
    },
  );

  testWidgets(
    'a club change ignores an in-flight list from the previous club',
    (tester) async {
      final fixture = _Fixture();
      final previous = Completer<Object>();
      await fixture.start(tester, (r) {
        expect(r.path, _calls);
        return r.headers['X-Association-Id'] == '1'
            ? previous.future
            : [_convocation('PENDING', 'Sud')];
      });
      bool previousRequestStarted() => fixture.requests.any(
        (r) => r.path == _calls && r.headers['X-Association-Id'] == '1',
      );
      for (var frame = 0; frame < 10 && !previousRequestStarted(); frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(previousRequestStarted(), isTrue);
      await fixture.storage.saveActiveAssociationId(2);
      await tester.pumpAndSettle();
      expect(find.text('Contre Sud'), findsOneWidget);
      previous.complete([_convocation('PENDING', 'Nord')]);
      await tester.pumpAndSettle();
      expect(find.text('Contre Nord'), findsNothing);
      expect(find.text('Contre Sud'), findsOneWidget);
      expect(
        fixture.requests
            .firstWhere((r) => r.path == _calls)
            .cancelToken!
            .isCancelled,
        isTrue,
      );
    },
  );

  testWidgets('403 refreshes context and closes the module when disabled', (
    tester,
  ) async {
    final fixture = _Fixture();
    await fixture.start(tester, (r) {
      fixture.enabled = false;
      _fail(r, 403);
    });
    await tester.pumpAndSettle();
    expect(
      fixture.requests.where((r) => r.path == '/api/mobile/context'),
      hasLength(2),
    );
    expect(
      find.text('Football est indisponible pour ce club.'),
      findsOneWidget,
    );
  });

  testWidgets('foreground resume refreshes the pending badge', (tester) async {
    final fixture = _Fixture();
    var response = 'PENDING';
    await fixture.start(tester, (r) => [_convocation(response, 'Nord')]);
    await tester.pumpAndSettle();
    expect(find.text('1 en attente'), findsOneWidget);
    response = 'ACCEPTED';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('1 en attente'), findsNothing);
    expect(find.textContaining('Présent'), findsOneWidget);
  });

  for (final (kickoff, players) in [
    (
      '2099-01-19T15:00:00',
      [
        {'membershipId': 9, 'name': 'Camille'},
      ],
    ),
    ('2020-01-19T15:00:00', <Object>[]),
  ]) {
    testWidgets(
      'admin cannot start without the required kickoff and lineup ($kickoff)',
      (tester) async {
        final fixture = _Fixture()..role = 'ADMIN';
        await fixture.start(tester, (request) {
          expect(request.method, 'GET');
          return switch (request.path) {
            _calls => <Object>[],
            _matches => [
              {'id': 8, 'opponent': 'Nord', 'kickoff': kickoff},
            ],
            _tracking => {
              'status': 'NOT_STARTED',
              'goals': 0,
              'opponentGoals': 0,
              'participants': players,
              'events': [],
            },
            _ => throw StateError('Unexpected tracking request'),
          };
        }, location: '/football/matches/8');
        await tester.pumpAndSettle();
        final start = find.widgetWithText(FilledButton, 'Ouvrir le suivi');
        expect(tester.widget<FilledButton>(start).onPressed, isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'coach records events, retries the same key, corrects the score and finishes',
    (tester) async {
      final fixture = _Fixture()..role = 'COACH';
      var status = 'NOT_STARTED';
      var interrupted = false;
      final events = <Map<String, dynamic>>[];
      final submissions = <Map<String, dynamic>>[];
      Map<String, dynamic> tracking() => {
        'status': status,
        'goals': events.where((event) => event['type'] == 'GOAL').length,
        'opponentGoals': events
            .where((event) => event['type'] == 'OPPONENT_GOAL')
            .length,
        'participants': [
          {'membershipId': 9, 'name': 'Camille'},
          {'membershipId': 10, 'name': 'Sam'},
        ],
        'events': events.toList(),
      };
      await fixture.start(tester, (r) {
        expect(r.headers['X-Association-Id'], '1');
        switch ((r.method, r.path)) {
          case ('GET', _calls):
            return <Object>[];
          case ('GET', _matches):
            return [
              {'id': 8, 'opponent': 'Nord', 'kickoff': '2020-01-19T15:00:00'},
            ];
          case ('GET', _tracking):
            return tracking();
          case ('POST', '$_tracking/start'):
            status = 'IN_PROGRESS';
            return tracking();
          case ('POST', '$_tracking/events'):
            final payload = Map<String, dynamic>.from(r.data as Map);
            submissions.add(payload);
            if (!events.any(
              (event) => event['entryKey'] == payload['entryKey'],
            )) {
              events.add({'id': submissions.length, ...payload});
            }
            if (!interrupted) {
              interrupted = true;
              throw DioException(
                requestOptions: r,
                type: DioExceptionType.connectionError,
              );
            }
            return tracking();
          case ('DELETE', '$_tracking/events/1'):
            events.removeWhere((event) => event['id'] == 1);
            return tracking();
          case ('POST', '$_tracking/finish'):
            status = 'FINISHED';
            return tracking();
          default:
            throw StateError('Unexpected request: ${r.method} ${r.path}');
        }
      });
      await tester.pumpAndSettle();
      await _tap(tester, 'Suivi des matchs');
      await _tap(tester, 'Contre Nord');
      await _tap(tester, 'Ouvrir le suivi');
      await _tap(tester, 'But');
      await _tap(tester, 'Buteur');
      await _tap(tester, 'Camille');
      await _tap(tester, 'Aucune');
      await _tap(tester, 'Sam');
      await tester.enterText(find.byType(TextFormField), '151');
      await _tap(tester, 'Enregistrer');
      expect(find.text('Entre une minute de 1 à 150.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '27');
      await _tap(tester, 'Enregistrer');
      await _tap(tester, 'Renvoyer le même événement');
      expect(submissions[0], submissions[1]);
      expect(
        submissions.first['entryKey'],
        matches(RegExp(r'^[0-9a-f-]{36}$')),
      );
      expect(submissions.first['playerMembershipId'], 9);
      expect(submissions.first['assistMembershipId'], 10);
      expect(submissions.first['minute'], 27);
      expect(find.text('1 – 0'), findsOneWidget);
      expect(events, hasLength(1));

      await _tap(tester, 'But');
      await _tap(tester, 'Buteur');
      await _tap(tester, 'Camille');
      await _tap(tester, 'Enregistrer');
      expect(submissions.last['assistMembershipId'], isNull);
      expect(
        submissions.last['entryKey'],
        isNot(submissions.first['entryKey']),
      );

      await _tap(tester, 'But adverse');
      await _tap(tester, 'Enregistrer');
      expect(submissions.last['playerMembershipId'], isNull);
      expect(submissions.last['assistMembershipId'], isNull);
      for (final (label, type) in [
        ('Carton jaune', 'YELLOW_CARD'),
        ('Carton rouge', 'RED_CARD'),
      ]) {
        await _tap(tester, label);
        await _tap(tester, 'Joueur');
        await _tap(tester, 'Sam');
        await _tap(tester, 'Enregistrer');
        expect(submissions.last['type'], type);
        expect(submissions.last['playerMembershipId'], 10);
        expect(submissions.last['assistMembershipId'], isNull);
      }
      await tester.ensureVisible(find.byTooltip('Retirer but').first);
      await tester.tap(find.byTooltip('Retirer but').first);
      await tester.pumpAndSettle();
      await _tap(tester, 'Retirer');
      expect(events.where((event) => event['type'] == 'GOAL'), hasLength(1));
      await _tap(tester, 'Clôturer le suivi');
      await _tap(tester, 'Clôturer');
      expect(status, 'FINISHED');
      expect(find.text('Match terminé'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'But'), findsNothing);
      expect(find.byTooltip('Retirer but'), findsNothing);
    },
  );
}
