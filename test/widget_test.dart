import 'package:asaspp_app/app/router/app_router.dart';
import 'package:asaspp_app/core/network/auth_session.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:asaspp_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    sessionExpired.value = false;
    appRouter.go('/splash');
  });
  tearDown(() => sessionExpired.value = false);

  testWidgets('opens the member login from splash', (tester) async {
    await tester.pumpWidget(const AsasppApp());
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/pngs/logo_multiasso.png',
      ),
      findsOneWidget,
    );
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text('0'), findsNothing);
  });
  testWidgets('forgotten password reuses the login email and validates it', (
    tester,
  ) async {
    await tester.pumpWidget(const AsasppApp());
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Adresse e-mail'),
      'membre@example.test',
    );
    await tester.tap(find.text('Mot de passe oublié ?'));
    await tester.pumpAndSettle();
    expect(find.text('membre@example.test'), findsWidgets);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Adresse e-mail'),
      'adresse-incomplete',
    );
    await tester.tap(find.text('Envoyer le lien'));
    await tester.pumpAndSettle();
    expect(find.text('Saisis une adresse e-mail valide.'), findsOneWidget);
    await tester.tap(find.text('Retour à la connexion'));
    await tester.pumpAndSettle();
    expect(find.text('Se connecter'), findsOneWidget);
  });

  testWidgets(
    'a reset link opens without a session and mismatches are rejected',
    (tester) async {
      await tester.pumpWidget(const AsasppApp());
      await tester.pumpAndSettle();
      sessionExpired.value = true;
      appRouter.go('/reset-password?token=${'a' * 43}');
      await tester.pumpAndSettle();
      expect(find.text('Changer mon mot de passe'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nouveau mot de passe'),
        'synthetic-password-one',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirmer le mot de passe'),
        'synthetic-password-two',
      );
      await tester.tap(find.text('Changer mon mot de passe'));
      await tester.pumpAndSettle();
      expect(
        find.text('Les mots de passe doivent être identiques.'),
        findsOneWidget,
      );

      appRouter.go('/reset-password');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demander un nouveau lien'));
      await tester.pumpAndSettle();
      expect(find.text('Envoyer le lien'), findsOneWidget);
    },
  );

  testWidgets('a closed session redirects protected navigation to login', (
    tester,
  ) async {
    await tester.pumpWidget(const AsasppApp());
    await tester.pumpAndSettle();
    sessionExpired.value = true;
    appRouter.go('/admin-home');
    await tester.pumpAndSettle();
    expect(find.text('Se connecter'), findsOneWidget);
    expect(appRouter.routeInformationProvider.value.uri.path, '/login');
  });
  testWidgets(
    'opening an occurrence link without arguments restores a safe screen',
    (tester) async {
      await tester.pumpWidget(const AsasppApp());
      await tester.pumpAndSettle();
      appRouter.go('/covoiturage/join');
      await tester.pumpAndSettle();
      expect(find.text('Se connecter'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
