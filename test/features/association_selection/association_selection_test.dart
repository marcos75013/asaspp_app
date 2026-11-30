import 'package:asaspp_app/features/association_selection/presentation/pages/association_welcome_page.dart';
import 'package:asaspp_app/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:asaspp_app/features/auth/presentation/data/models/mobile_auth_api_service.dart';
import 'package:asaspp_app/features/auth/presentation/data/models/mobile_login_request.dart';
import 'package:asaspp_app/features/auth/presentation/data/models/mobile_login_response.dart';
import 'package:asaspp_app/features/auth/presentation/widgets/login_form.dart';
import 'package:asaspp_app/features/context/data/models/mobile_association_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:asaspp_app/core/network/api_client.dart';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/association_selection/presentation/pages/association_selection_page.dart';
import 'package:asaspp_app/features/context/cubit/context_cubit.dart';
import 'package:asaspp_app/features/context/data/models/association_role.dart';
import 'package:asaspp_app/features/context/data/models/mobile_context_model.dart';
import 'package:asaspp_app/features/context/data/services/mobile_context_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ContextApi extends MobileContextApiService {
  _ContextApi(this.fixture) : super(ApiClient(AuthStorage()));
  final MobileContextModel fixture;

  @override
  Future<MobileContextModel> getContext() async => fixture;
}

class _AuthApi extends MobileAuthApiService {
  _AuthApi() : super(ApiClient(AuthStorage()));

  @override
  Future<MobileLoginResponse> login(MobileLoginRequest request) async =>
      const MobileLoginResponse(
        token: 'test-session',
        platformRole: 'NONE',
        associations: [],
      );
}

void main() {
  testWidgets('single club login opens the animated club screen before home', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final fixture = MobileContextModel.fromJson({
      'user': {'id': 42},
      'associations': [
        {'id': 8, 'name': 'Club Unique', 'logoUrl': '/club-unique.png'},
      ],
    });
    final auth = AuthCubit(
      authApiService: _AuthApi(),
      contextApiService: _ContextApi(fixture),
      authStorage: AuthStorage(),
    );
    addTearDown(auth.close);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => BlocProvider.value(
            value: auth,
            child: const Scaffold(
              body: SingleChildScrollView(child: LoginForm()),
            ),
          ),
        ),
        GoRoute(
          path: '/association-welcome',
          builder: (_, state) => AssociationWelcomePage(
            association: state.extra! as MobileAssociationModel,
          ),
        ),
        GoRoute(
          path: '/home',
          builder: (_, _) => const Scaffold(body: Text('Accueil du club')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await auth.login(email: 'member@example.test', password: 'test');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(AssociationWelcomePage), findsOneWidget);
    expect(find.text('Club Unique'), findsOneWidget);
    expect(find.text('Accueil du club'), findsNothing);
    final image = tester.widget<Image>(
      find.descendant(
        of: find.byType(AssociationWelcomePage),
        matching: find.byType(Image),
      ),
    );
    expect((image.image as NetworkImage).url, endsWith('/club-unique.png'));
    expect(await AuthStorage().getActiveAssociationId(), 8);
    final splashLogo = find.descendant(
      of: find.byType(AssociationWelcomePage),
      matching: find.byType(Image),
    );
    expect(tester.getSize(splashLogo).width, greaterThan(300));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(AssociationWelcomePage), findsOneWidget);
    expect(find.text('Accueil du club'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Accueil du club'), findsOneWidget);
  });

  testWidgets(
    'switching club persists the id and reloads its identity and permissions',
    (tester) async {
      SharedPreferences.setMockInitialValues({'active_association_id': 1});
      final fixture = MobileContextModel.fromJson({
        'user': {'id': 42},
        'associations': [
          {
            'id': 1,
            'name': 'Club A',
            'role': 'ADMIN',
            'modules': ['QUIZ'],
          },
          {
            'id': 2,
            'name': 'Club B',
            'logoUrl': '/club-b.png',
            'role': 'MEMBER',
            'modules': ['DOCUMENT_LIBRARY'],
          },
        ],
        'activeAssociation': {'id': 1, 'name': 'Club A', 'role': 'ADMIN'},
      });
      final router = GoRouter(
        initialLocation: '/select',
        routes: [
          GoRoute(
            path: '/select',
            builder: (_, _) => AssociationSelectionPage(mobileContext: fixture),
          ),
          GoRoute(
            path: '/home',
            builder: (_, _) => const Scaffold(body: Text('Accueil du club')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ListTile>(find.widgetWithText(ListTile, 'Club A'))
            .selected,
        isTrue,
      );
      await tester.tap(find.text('Club B'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continuer'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Accueil du club'), findsNothing);
      expect(find.text('Club A'), findsNothing);
      expect(find.text('Club B'), findsOneWidget);
      final logo = tester.widget<Image>(find.byType(Image));
      expect((logo.image as NetworkImage).url, endsWith('/club-b.png'));
      expect(await AuthStorage().getActiveAssociationId(), 2);
      await tester.pumpAndSettle();
      expect(find.text('Accueil du club'), findsOneWidget);
      expect(await AuthStorage().getActiveAssociationId(), 2);

      final updated = MobileContextModel.fromJson({
        'user': {'id': 42},
        'associations': [
          {
            'id': 2,
            'name': 'Club B',
            'logoUrl': '/club-b.png',
            'role': 'MEMBER',
            'modules': ['DOCUMENT_LIBRARY'],
          },
        ],
      });
      final cubit = ContextCubit(
        contextApiService: _ContextApi(updated),
        authStorage: AuthStorage(),
      );
      addTearDown(cubit.close);
      await cubit.loadContext();
      final association = cubit.state.context?.currentAssociation;
      expect(association?.associationId, 2);
      expect(association?.logoUrl, '/club-b.png');
      expect(association?.role, AssociationRole.member);
      expect(association?.modules, ['DOCUMENT_LIBRARY']);
    },
  );
}
