import 'dart:ui' show CheckedState;

import 'package:asaspp_app/features/association_selection/presentation/pages/association_welcome_page.dart';
import 'package:asaspp_app/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:asaspp_app/features/auth/presentation/data/models/mobile_auth_api_service.dart';
import 'package:asaspp_app/features/auth/presentation/data/models/mobile_login_request.dart';
import 'package:asaspp_app/features/auth/presentation/data/models/mobile_login_response.dart';
import 'package:asaspp_app/features/auth/presentation/widgets/login_form.dart';
import 'package:asaspp_app/features/context/data/models/mobile_association_model.dart';
import 'package:asaspp_app/features/splash/presentation/pages/splash_screen.dart';
import 'package:asaspp_app/main_scaffold.dart';
import 'package:dio/dio.dart';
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
import 'package:flutter/services.dart';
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
        refreshToken: 'test-refresh',
        platformRole: 'NONE',
        associations: [],
      );
}

void main() {
  testWidgets('a login without an active club cannot restore a session', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'active_association_id': 8,
      'auth_token': 'legacy-token',
    });
    FlutterSecureStorage.setMockInitialValues({});
    final storage = AuthStorage();
    final auth = AuthCubit(
      authApiService: _AuthApi(),
      contextApiService: _ContextApi(
        MobileContextModel.fromJson({
          'user': {'id': 42},
          'associations': [],
        }),
      ),
      authStorage: storage,
    );
    addTearDown(auth.close);
    final router = GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
        GoRoute(
          path: '/login',
          builder: (_, _) => BlocProvider.value(
            value: auth,
            child: const Scaffold(
              body: SingleChildScrollView(child: LoginForm()),
            ),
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
    await tester.pumpAndSettle();
    expect(find.text('Aucune association active pour ce compte.'), findsOne);
    expect(await storage.getSession(), (token: null, refreshToken: null));
    expect(await storage.getActiveAssociationId(), isNull);

    router.go('/splash');
    await tester.pumpAndSettle();
    expect(find.byType(LoginForm), findsOneWidget);
    expect(find.text('Accueil du club'), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets('club choice works with large text in ${brightness.name}', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final fixture = MobileContextModel.fromJson({
        'user': {'id': 42},
        'associations': [
          {'id': 1, 'name': 'Club de plongée de démonstration'},
          {'id': 2, 'name': 'Club de tennis de démonstration'},
        ],
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: AssociationSelectionPage(mobileContext: fixture),
        ),
      );
      await tester.pumpAndSettle();
      final group = find.byType(RadioGroup<int>);
      expect(tester.widget<RadioGroup<int>>(group).groupValue, 1);
      final tennis = find.widgetWithText(
        RadioListTile<int>,
        'Club de tennis de démonstration',
      );
      final tennisTitle = find.text('Club de tennis de démonstration');
      expect(tester.widget<Text>(tennisTitle).maxLines, isNull);
      expect(
        tester
            .getSemantics(tennis)
            .getSemanticsData()
            .flagsCollection
            .isChecked,
        CheckedState.isFalse,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(tester.widget<RadioGroup<int>>(group).groupValue, 2);
      expect(
        tester
            .getSemantics(tennis)
            .getSemanticsData()
            .flagsCollection
            .isChecked,
        CheckedState.isTrue,
      );
      final continueButton = find.widgetWithText(FilledButton, 'Continuer');
      await tester.scrollUntilVisible(continueButton, 100);
      expect(tester.widget<FilledButton>(continueButton).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    });
  }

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

  testWidgets('switching from the profile reloads the home and its events', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'active_association_id': 1});
    FlutterSecureStorage.setMockInitialValues({});
    final fixture = MobileContextModel.fromJson({
      'user': {'id': 42, 'firstName': 'Camille'},
      'associations': [
        {
          'id': 1,
          'name': 'Club A',
          'role': 'ADMIN',
          'modules': ['QUIZ', 'EVENTS'],
        },
        {
          'id': 2,
          'name': 'Club B',
          'logoUrl': '/club-b.png',
          'role': 'MEMBER',
          'modules': ['DOCUMENT_LIBRARY', 'EVENTS'],
        },
      ],
      'activeAssociation': {'id': 1, 'name': 'Club A', 'role': 'ADMIN'},
    });
    final storage = AuthStorage();
    final apiClient = ApiClient(storage);
    final eventRequests = <String>[];
    apiClient.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          final club = request.headers['X-Association-Id'] as String?;
          final events = request.path == '/api/mobile/events';
          if (events && club != null && eventRequests.lastOrNull != club) {
            eventRequests.add(club);
          }
          handler.resolve(
            Response(
              requestOptions: request,
              data: events
                  ? {
                      'content': [
                        {
                          'id': club == '1' ? 100 : 200,
                          'title': club == '1'
                              ? 'Rendez-vous A'
                              : 'Rendez-vous B',
                          'startDate': '2099-06-08T09:00:00',
                        },
                      ],
                    }
                  : <dynamic>[],
            ),
          );
        },
      ),
    );
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, _) => BlocProvider(
            create: (_) => ContextCubit(
              contextApiService: _ContextApi(fixture),
              authStorage: storage,
            )..loadContext(),
            child: MainScaffold(apiClient: apiClient),
          ),
        ),
        GoRoute(
          path: '/association-selection',
          builder: (_, state) => AssociationSelectionPage(
            mobileContext: state.extra! as MobileContextModel,
          ),
        ),
        GoRoute(
          path: '/association-welcome',
          builder: (_, state) => AssociationWelcomePage(
            association: state.extra! as MobileAssociationModel,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('Club A'), findsOneWidget);
    expect(find.text('Rendez-vous A'), findsOneWidget);
    expect(eventRequests, ['1']);

    Future<void> openAssociations() async {
      await tester.tap(find.byTooltip('Mon profil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mes associations'));
      await tester.pumpAndSettle();
    }

    await openAssociations();
    expect(
      tester.widget<RadioGroup<int>>(find.byType(RadioGroup<int>)).groupValue,
      1,
    );
    await tester.tap(find.text('Club B'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final splash = find.byType(AssociationWelcomePage);
    expect(
      find.descendant(of: splash, matching: find.text('Club B')),
      findsOneWidget,
    );
    final logo = tester.widget<Image>(
      find.descendant(of: splash, matching: find.byType(Image)),
    );
    expect((logo.image as NetworkImage).url, endsWith('/club-b.png'));

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(await storage.getActiveAssociationId(), 2);
    expect(find.text('Club B'), findsOneWidget);
    expect(find.text('Rendez-vous B'), findsOneWidget);
    expect(find.text('Rendez-vous A'), findsNothing);
    final homeContext = tester.element(find.byType(MainScaffold));
    final association = homeContext
        .read<ContextCubit>()
        .state
        .context
        ?.currentAssociation;
    expect(association?.role, AssociationRole.member);
    expect(association?.modules, ['DOCUMENT_LIBRARY', 'EVENTS']);

    await openAssociations();
    expect(
      tester.widget<RadioGroup<int>>(find.byType(RadioGroup<int>)).groupValue,
      2,
    );
    await tester.tap(find.text('Club A'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuer'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(await storage.getActiveAssociationId(), 1);
    expect(find.text('Club A'), findsOneWidget);
    expect(find.text('Rendez-vous A'), findsOneWidget);
    expect(find.text('Rendez-vous B'), findsNothing);
    expect(eventRequests, ['1', '2', '1']);
  });
}
