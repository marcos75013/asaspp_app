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
  String? currentUserStatus;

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
          {
            'firstName': 'Alice',
            'lastName': 'Martin',
            'level': 'Niveau 2',
            'status': 'GOING',
          },
          {'firstName': 'Benoît', 'lastName': 'Durand', 'status': null},
        ]),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    if (options.method == 'PUT') {
      expect(options.path, '/api/events/1/participation');
      currentUserStatus =
          (options.data as Map<String, dynamic>)['status'] as String;
    }
    final items = options.path == '/api/mobile/events'
        ? []
        : [
            {
              'id': 1,
              'title': 'Séance future',
              'location': 'Piscine municipale',
              'goingCount': currentUserStatus == 'GOING' ? 2 : 1,
              'currentUserStatus': currentUserStatus,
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
        jsonEncode(items.first),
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
    testWidgets('responds to a training in ${brightness.name}', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final client = ApiClient(
        AuthStorage(),
        apiConfig: const ApiConfig(baseUrl: 'https://example.test'),
      );
      final adapter = Adapter();
      client.dio.httpClientAdapter = adapter;
      final theme = PulseTheme.build(brightness);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: TrainingCalendarPage(apiClient: client),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('À venir'), findsOneWidget);
      expect(find.text('Passés'), findsOneWidget);
      expect(find.text('Séance future'), findsOneWidget);
      expect(find.text('Séance passée'), findsNothing);
      await tester.tap(find.text('Passés'));
      await tester.pumpAndSettle();
      expect(find.text('Séance passée'), findsOneWidget);
      await tester.tap(find.text('À venir'));
      await tester.pumpAndSettle();
      expect(find.text('Présent'), findsOneWidget);
      expect(find.text('Absent'), findsOneWidget);
      expect(find.textContaining('Piscine municipale · '), findsOneWidget);
      final futureDate = DateTime.now().add(const Duration(days: 5));
      if (futureDate.weekday < DateTime.now().weekday) {
        await tester.tap(find.byTooltip('Semaine suivante'));
        await tester.pumpAndSettle();
      }
      final scheduledDay = find.bySemanticsLabel(
        RegExp(' ${futureDate.day} .*rendez-vous prévu'),
      );
      expect(scheduledDay, findsOneWidget);
      await tester.tap(scheduledDay);
      await tester.pumpAndSettle();
      expect(find.text('Séance future'), findsOneWidget);
      await tester.tap(find.text('Mes événements'));
      await tester.pumpAndSettle();
      expect(find.text('Séance future'), findsNothing);
      await tester.tap(find.text('À venir'));
      await tester.pumpAndSettle();

      void expectSelection([String? selectedLabel]) {
        for (final (label, color) in const [
          ('Présent', Color(0xFF43CB7A)),
          ('Absent', Color(0xFFFF717B)),
        ]) {
          final button = find.widgetWithText(OutlinedButton, label);
          final selected = label == selectedLabel;
          final semantics = find.ancestor(
            of: button,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics && widget.properties.selected != null,
            ),
          );
          expect(
            tester.widget<Semantics>(semantics).properties.selected,
            selected,
          );
          final style = tester.widget<OutlinedButton>(button).style!;
          expect(
            style.backgroundColor?.resolve({}),
            selected ? color : theme.colorScheme.surface,
          );
        }
      }

      expectSelection();
      await tester.tap(find.text('Absent'));
      await tester.pumpAndSettle();
      expect(adapter.currentUserStatus, 'NOT_GOING');
      expectSelection('Absent');

      await tester.tap(find.text('Présent'));
      await tester.pumpAndSettle();
      expect(adapter.currentUserStatus, 'GOING');
      expectSelection('Présent');
      await tester.tap(find.text('Mes événements'));
      await tester.pumpAndSettle();
      expect(find.text('Séance future'), findsOneWidget);
      await tester.tap(find.text('À venir'));
      await tester.pumpAndSettle();
      expect(find.text('2 présent(s) · Voir les participants'), findsOneWidget);
      await tester.tap(find.text('2 présent(s) · Voir les participants'));
      await tester.pumpAndSettle();
      expect(find.text('Présents (1)'), findsOneWidget);
      expect(find.text('Alice Martin'), findsOneWidget);
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Alice Martin'),
          matching: find.text('Niveau 2'),
        ),
        findsOneWidget,
      );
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
      expectSelection('Présent');
      final refresh = tester.widget<RefreshIndicator>(
        find.byType(RefreshIndicator),
      );
      final refreshed = refresh.onRefresh();
      await tester.pumpAndSettle();
      await refreshed;
      expectSelection('Présent');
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
    expect(find.text('Impossible de charger l’agenda.'), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
  });
}
