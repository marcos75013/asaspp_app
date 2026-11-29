import 'package:asaspp_app/features/context/data/models/association_role.dart';
import 'package:asaspp_app/features/context/data/models/mobile_association_model.dart';
import 'package:asaspp_app/features/home_page_admin/presentation/widgets/admin_access_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const admin = MobileAssociationModel(
  associationId: 1,
  associationName: 'A',
  role: AssociationRole.admin,
  modules: [],
);
const member = MobileAssociationModel(
  associationId: 2,
  associationName: 'B',
  role: AssociationRole.member,
  modules: [],
);
void main() {
  test(
    'vérifie le rôle de l’association sélectionnée et refuse les associations inconnues',
    () {
      final association = {'id': 1, 'name': 'Club', 'active': true};
      final data = {
        'association': association,
        'roles': ['ADMIN'],
        'modules': ['EVENTS'],
      };
      expect(adminAssociation(data, 1)?.associationName, 'Club');
      expect(adminAssociation(data, 2), isNull);
      expect(
        adminAssociation({
          ...data,
          'roles': ['MEMBER'],
        }, 1),
        isNull,
      );
      expect(
        adminAssociation({
          ...data,
          'association': {...association, 'active': false},
        }, 1),
        isNull,
      );
    },
  );
  testWidgets('un éditeur ouvert pour un autre club reste inaccessible', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAccessGuard(
          associationId: member.associationId,
          loadAssociation: () async => admin,
          builder: (_, _) => const Text('Contenu admin'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Contenu admin'), findsNothing);
  });
  testWidgets(
    'le formulaire garde son brouillon au retour puis se ferme si le rôle change',
    (tester) async {
      var authorized = true;
      await tester.pumpWidget(
        MaterialApp(
          home: AdminAccessGuard(
            loadAssociation: () async => authorized ? admin : member,
            builder: (_, _) => const Scaffold(body: TextField()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Brouillon');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Brouillon'), findsOneWidget);
      authorized = false;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(
        find.textContaining('réservé aux administrateurs'),
        findsOneWidget,
      );
    },
  );

  testWidgets('un membre ne voit pas la page admin', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAccessGuard(
          loadAssociation: () async => member,
          builder: (_, _) => const Text('Contenu admin'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Contenu admin'), findsNothing);
    expect(find.textContaining('réservé aux administrateurs'), findsOneWidget);
  });
  testWidgets('un admin accède à la page et une erreur ne donne pas accès', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAccessGuard(
          loadAssociation: () async => admin,
          builder: (_, _) => const Text('Contenu admin'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Contenu admin'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAccessGuard(
          key: const ValueKey('error'),
          loadAssociation: () async => throw Exception(),
          builder: (_, _) => const Text('Contenu admin'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Contenu admin'), findsNothing);
    expect(find.text('Réessayer'), findsOneWidget);
  });
}
