import 'package:asaspp_app/core/theme/pulse_theme.dart';
import 'package:asaspp_app/core/widgets/pulse_association_header.dart';
import 'package:asaspp_app/features/context/data/models/association_role.dart';
import 'package:asaspp_app/features/context/data/models/mobile_association_model.dart';
import 'package:asaspp_app/features/home_page_admin/presentation/pages/create_album_form.dart';
import 'package:asaspp_app/features/home_page_admin/presentation/pages/album_management_page.dart';
import 'package:asaspp_app/features/home_page_admin/presentation/pages/create_event_form.dart';
import 'package:asaspp_app/features/home_page_admin/presentation/pages/create_training_form.dart';
import 'package:asaspp_app/features/home_page_admin/presentation/pages/document_form.dart';
import 'package:asaspp_app/features/home_page_admin/presentation/pages/home_page_admin.dart';
import 'package:asaspp_app/features/home_page_admin/presentation/pages/payment_link_form.dart';
import 'package:asaspp_app/features/home_page_admin/presentation/pages/write_message_form.dart';
import 'package:asaspp_app/features/home_page_admin/presentation/widgets/admin_access_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const club = MobileAssociationModel(
  associationId: 21,
  associationName: 'Club Pulse',
  role: AssociationRole.admin,
  modules: [],
);

const destinations = {
  'Créer un événement': CreateEventForm,
  'Créer un entraînement': CreateTrainingForm,
  'Publier un message': WriteMessageForm,
  'Créer un album photo': CreateAlbumForm,
  'Gérer les albums photo': AlbumManagementPage,
  'Ajouter un lien de paiement': PaymentLinkForm,
  'Ajouter un fichier ou un lien': DocumentForm,
};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'active_association_id': 21});
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets('un membre rétrogradé ne peut pas ouvrir un formulaire', (
    tester,
  ) async {
    var administrator = true;
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAccessGuard(
          loadAssociation: () async => administrator
              ? club
              : const MobileAssociationModel(
                  associationId: 21,
                  associationName: 'Club Pulse',
                  role: AssociationRole.member,
                  modules: [],
                ),
          builder: (_, verified) => HomePageAdmin(association: verified),
        ),
      ),
    );
    await tester.pumpAndSettle();
    administrator = false;
    await tester.tap(find.text('Créer un événement'));
    await tester.pumpAndSettle();
    expect(find.byType(CreateEventForm), findsNothing);
    expect(find.textContaining('réservé aux administrateurs'), findsOneWidget);
  });

  for (final mode in Brightness.values) {
    testWidgets('le tableau de bord en mode ${mode.name} ouvre ses actions', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: PulseTheme.build(mode),
          home: AdminAccessGuard(
            loadAssociation: () async => club,
            builder: (_, verified) => HomePageAdmin(association: verified),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Club Pulse'), findsOneWidget);
      expect(
        tester
            .widget<PulseAssociationHeader>(find.byType(PulseAssociationHeader))
            .name,
        club.associationName,
      );
      expect(find.text('Espace administrateur'), findsOneWidget);
      expect(find.text('Agenda'), findsOneWidget);
      expect(find.text('Vie du club'), findsOneWidget);
      expect(find.text('Ressources'), findsOneWidget);
      expect(find.byType(ListTile), findsNWidgets(destinations.length));
      final theme = Theme.of(tester.element(find.byType(Scaffold)));
      expect(theme.brightness, mode);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        theme.scaffoldBackgroundColor,
      );
      for (final entry in destinations.entries) {
        final label = find.text(entry.key);
        await tester.ensureVisible(label);
        await tester.tap(label);
        await tester.pumpAndSettle();
        expect(find.byType(entry.value), findsOneWidget, reason: entry.key);
        await tester.tap(find.byTooltip('Retour'));
        await tester.pumpAndSettle();
        expect(find.byType(HomePageAdmin), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
