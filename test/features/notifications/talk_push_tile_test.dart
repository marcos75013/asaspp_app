import 'package:asaspp_app/core/network/api_client.dart';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/notifications/data/talk_push.dart';
import 'package:asaspp_app/features/notifications/presentation/widgets/talk_push_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Device extends TalkPush {
  _Device(this.status) : super(ApiClient(AuthStorage()), member: 3, club: 7);
  String status;
  int taps = 0;
  String rideStatus = 'ready';

  @override
  Future<String> prepareCarpool() async => rideStatus;

  @override
  Future<String> enableCarpool() async => rideStatus = 'enabled';

  @override
  Future<void> disableCarpool() async {
    rideStatus = 'ready';
  }

  @override
  Future<String> prepare() async => status;
  @override
  Future<String> enable() async {
    taps++;
    return status = 'enabled';
  }

  @override
  Future<void> disable() async {
    status = 'ready';
  }
}

void main() {
  testWidgets('permission demandée uniquement après activation explicite', (
    tester,
  ) async {
    final device = _Device('ready');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TalkPushTile(push: device, followedReplies: true)),
      ),
    );
    await tester.pumpAndSettle();
    expect(device.taps, 0);
    await tester.tap(find.text('Activer sur cet appareil'));
    await tester.pumpAndSettle();
    expect(device.taps, 1);
    await tester.tap(find.text('Désactiver'));
    await tester.pumpAndSettle();
    expect(find.text('Activer sur cet appareil'), findsOneWidget);
  });
  testWidgets('un passager peut activer son appareil pour les trajets seuls', (
    tester,
  ) async {
    final device = _Device('ready');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TalkPushTile(push: device, followedReplies: false),
              TalkPushTile(push: device, followedReplies: true, carpool: true),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Activer sur cet appareil'), findsOneWidget);
    await tester.tap(find.text('Activer sur cet appareil'));
    await tester.pumpAndSettle();
    expect(device.taps, 0);
    expect(device.rideStatus, 'enabled');
    await tester.tap(find.text('Désactiver'));
    await tester.pumpAndSettle();
    expect(device.rideStatus, 'ready');
  });

  testWidgets('installation Safari et préférence de suivi désactivée', (
    tester,
  ) async {
    final device = _Device('install');
    Future<void> show(bool enabled) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TalkPushTile(push: device, followedReplies: enabled),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(true);
    expect(find.textContaining('Sur l’écran d’accueil'), findsOneWidget);
    await show(false);
    expect(find.textContaining('Active les alertes'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
  });
}
