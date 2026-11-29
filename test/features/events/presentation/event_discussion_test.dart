import 'package:asaspp_app/core/network/api_client.dart';
import 'package:asaspp_app/core/widgets/member_avatar.dart';
import 'package:asaspp_app/core/widgets/pulse_chat.dart';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/events/presentation/pages/event_discussion_page.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'chat bubbles, pagination, sending and permissions in ${brightness.name}',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        FlutterSecureStorage.setMockInitialValues({});
        final storage = AuthStorage();
        await storage.saveSession('token', null);
        await storage.saveActiveAssociationId(12);
        final client = ApiClient(storage);
        final calls = <RequestOptions>[];
        Map<String, dynamic> message(int id, bool canDelete) => {
          'id': id,
          'author': id == 6 ? 'Camille' : 'Alex',
          if (id != 6) 'authorAvatarUrl': '/profile-images/alex',
          'body': 'Message $id',
          'own': id == 7 || id == 8,
          'canDelete': canDelete,
          'createdAt': '2026-11-27T09:00:00Z',
        };
        client.dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (request, handler) {
              calls.add(request);
              final older = request.queryParameters['before'] != null;
              final data = switch (request.method) {
                'GET' => {
                  'messages': [message(older ? 6 : 7, !older)],
                  'nextBefore': older ? null : 7,
                },
                'POST' => message(8, true),
                _ => null,
              };
              handler.resolve(Response(requestOptions: request, data: data));
            },
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: EventDiscussionPage(
              eventId: 42,
              title: 'Piscine',
              apiClient: client,
            ),
          ),
        );
        await tester.pumpAndSettle();
        void expectAvatar(int id, String name, String? url) {
          final bubble = find.ancestor(
            of: find.text('Message $id'),
            matching: find.byType(PulseChatBubble),
          );
          final avatar = find.descendant(
            of: bubble,
            matching: find.byType(MemberAvatar),
          );
          expect(tester.widget<MemberAvatar>(avatar).url, url);
          expect(
            tester.getCenter(avatar).dx,
            lessThan(
              tester
                  .getCenter(
                    find.descendant(of: bubble, matching: find.text(name)),
                  )
                  .dx,
            ),
          );
        }

        expectAvatar(7, 'Alex', '/profile-images/alex');
        expect(find.text('Message 7'), findsOneWidget);
        await tester.tap(find.text('Messages précédents'));
        await tester.pumpAndSettle();
        expectAvatar(6, 'Camille', null);
        expect(find.text('Message 6'), findsOneWidget);
        expect(
          tester.getCenter(find.text('Message 7')).dx,
          greaterThan(tester.getCenter(find.text('Message 6')).dx),
        );
        expect(
          tester.getCenter(find.text('Message 7')).dy,
          greaterThan(tester.getCenter(find.text('Message 6')).dy),
        );
        expect(find.text('Camille'), findsOneWidget);
        expect(find.byTooltip('Retirer le message'), findsOneWidget);
        await tester.tap(find.byTooltip('Retirer le message'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Retirer'));
        await tester.pumpAndSettle();
        expect(find.text('Message 7'), findsNothing);
        await tester.enterText(find.byType(TextField), ' Bonjour ');
        await tester.pump();
        await tester.tap(find.byTooltip('Publier'));
        await tester.pumpAndSettle();
        expectAvatar(8, 'Alex', '/profile-images/alex');
        expect(find.text('Message 8'), findsOneWidget);
        expect(calls.map((request) => request.method), [
          'GET',
          'GET',
          'DELETE',
          'POST',
        ]);
        expect(calls[1].queryParameters['before'], 7);
        expect(calls[2].path, '/api/events/42/discussion/7');
        expect(calls.last.path, '/api/events/42/discussion');
        expect(calls.last.data, {'body': 'Bonjour'});
        expect(
          calls.every(
            (request) =>
                request.headers['X-Association-Id'] == '12' &&
                request.headers['Authorization'] == 'Bearer token',
          ),
          isTrue,
        );
      },
    );
  }
}
