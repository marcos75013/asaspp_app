import 'dart:convert';
import 'dart:typed_data';
import 'package:asaspp_app/core/config/api_config.dart';
import 'package:asaspp_app/core/network/api_client.dart';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/core/theme/pulse_theme.dart';
import 'package:asaspp_app/features/events/presentation/pages/training_calendar_page.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Adapter implements HttpClientAdapter {
  final bool fail;
  Adapter({this.fail = false});
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    if (options.path.endsWith('/participants')) {
      return ResponseBody.fromString(
        jsonEncode([
          {'firstName': 'Alice', 'lastName': 'Martin', 'status': 'GOING'},
          {'firstName': 'Benoît', 'lastName': 'Durand', 'status': null},
        ]),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    final items = [
      {
        'id': 1,
        'title': 'Séance future',
        'location': 'Piscine municipale',
        'goingCount': 1,
        'startDate': DateTime.now()
            .add(const Duration(days: 5))
            .toIso8601String(),
      },
      {
        'id': 2,
        'title': 'Séance passée',
        'startDate': DateTime.now()
            .subtract(const Duration(days: 5))
            .toIso8601String(),
      },
    ];
    if (options.method == 'PUT') {
      return ResponseBody.fromString(
        jsonEncode({
          ...items.first,
          'currentUserStatus': 'GOING',
          'goingCount': 2,
        }),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({'content': items, 'last': true}),
      fail ? 500 : 200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('opens the training detail and returns in ${brightness.name}', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(360, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final client = ApiClient(
        AuthStorage(),
        apiConfig: const ApiConfig(baseUrl: 'https://example.test'),
      );
      client.dio.httpClientAdapter = Adapter();
      await tester.pumpWidget(
        MaterialApp(
          theme: PulseTheme.build(brightness),
          home: TrainingCalendarPage(apiClient: client),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('À venir'), findsOneWidget);
      expect(find.text('Terminés'), findsOneWidget);
      expect(find.text('Séance future'), findsOneWidget);
      expect(find.text('Séance passée'), findsOneWidget);
      expect(find.text('Présent'), findsOneWidget);
      expect(find.text('Absent'), findsOneWidget);
      expect(find.textContaining('Piscine municipale · '), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('À venir')).dy,
        lessThan(tester.getTopLeft(find.text('Terminés')).dy),
      );
      await tester.tap(find.text('Présent'));
      await tester.pumpAndSettle();
      expect(find.text('2 présent(s) · Voir les participants'), findsOneWidget);
      final present = tester.widget<OutlinedButton>(
        find.ancestor(
          of: find.text('Présent'),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(
        present.style?.backgroundColor?.resolve({}),
        brightness == Brightness.dark
            ? const Color(0xFF80E4D4)
            : const Color(0xFF006A60),
      );
      await tester.tap(find.text('2 présent(s) · Voir les participants'));
      await tester.pumpAndSettle();
      expect(find.text('Présents (1)'), findsOneWidget);
      expect(find.text('Alice Martin'), findsOneWidget);
      expect(find.text('Sans réponse (1)'), findsOneWidget);
      expect(find.text('Benoît Durand'), findsOneWidget);
      expect(find.text('Absents'), findsOneWidget);
      expect(find.byTooltip('Discussion'), findsOneWidget);
      final title = tester.widget<Text>(find.text('Séance future'));
      expect(title.style?.color, Colors.white);
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      expect(find.text('À venir'), findsOneWidget);
      expect(find.text('Séance future'), findsOneWidget);
    });
  }
  testWidgets('shows a retry when loading fails', (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final client = ApiClient(
      AuthStorage(),
      apiConfig: const ApiConfig(baseUrl: 'https://example.test'),
    );
    client.dio.httpClientAdapter = Adapter(fail: true);
    await tester.pumpWidget(
      MaterialApp(home: TrainingCalendarPage(apiClient: client)),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Impossible de charger les entraînements.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.refresh), findsOneWidget);
  });
}
