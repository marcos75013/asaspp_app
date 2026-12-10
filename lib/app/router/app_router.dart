import '../../features/association_selection/presentation/pages/association_welcome_page.dart';
import '../../features/context/data/models/mobile_association_model.dart';
import '../../features/notifications/data/club_push_target.dart';
import '../../features/notifications/presentation/cubit/club_alerts_cubit.dart';
import '../../features/football/presentation/football_page.dart';
import '../../features/dive_academy/presentation/dive_academy_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_client.dart';
import '../../core/network/auth_session.dart';
import '../../core/storage/auth_storage.dart';
import '../../features/annonces/presentation/data/models/ad_model.dart';
import '../../features/association_selection/presentation/pages/association_selection_page.dart';
import '../../features/carpool/presentation/carpool_route_args.dart';
import '../../features/carpool/presentation/pages/create_carpool_screen.dart';
import '../../features/carpool/presentation/pages/join_carpool_screen.dart';
import '../../features/context/cubit/context_cubit.dart';
import '../../features/context/data/models/mobile_context_model.dart';
import '../../features/context/data/services/mobile_context_api_service.dart';
import '../../features/ducumentslib/presentation/documents_library_page.dart';
import '../../features/home/data/models/next_event_model.dart';
import '../../features/home_page_admin/presentation/pages/home_page_admin.dart';
import '../../features/home_page_admin/presentation/widgets/admin_access_guard.dart';
import '../../features/paiement/presentation/pages/payment_list_page.dart';
import '../../features/quiz/presentation/pages/quiz_game_page.dart';
import '../../features/quiz/data/member_quiz.dart';
import '../../features/splash/presentation/pages/splash_screen.dart';
import '../../main_scaffold.dart';
import '../../features/annonces/presentation/pages/ad_detail_page.dart';
import '../../features/quiz/presentation/pages/quiz_page.dart';
import '../../features/auth/presentation/pages/login_screen.dart';
import '../../features/auth/presentation/pages/password_reset_page.dart';

// Preserve a notification across a sign-in in the same app window.
Uri? _pendingPushLink;

final GoRouter appRouter = GoRouter(
  initialLocation: '/splash',
  refreshListenable: sessionExpired,
  redirect: (context, state) {
    if (sessionExpired.value &&
        !const {
          '/login',
          '/forgot-password',
          '/reset-password',
        }.contains(state.matchedLocation)) {
      if (parseClubPushTarget(state.uri) != null) {
        _pendingPushLink = state.uri;
      }
      return '/login';
    }
    if (state.matchedLocation == '/home' && _pendingPushLink != null) {
      final link = _pendingPushLink!;
      _pendingPushLink = null;
      if (parseClubPushTarget(state.uri) == null) return link.toString();
    }
    return switch (state.matchedLocation) {
      '/association-welcome' when state.extra is! MobileAssociationModel =>
        '/splash',
      '/association-selection' when state.extra is! MobileContextModel =>
        '/splash',
      '/covoiturage/create' || '/covoiturage/join'
          when state.extra is! CarpoolRouteArgs &&
              state.extra is! NextEventModel =>
        '/splash',
      '/annonce/detail' when state.extra is! AdModel => '/splash',
      '/quiz/game' when state.extra is! MemberQuiz => '/quiz',
      _ => null,
    };
  },
  routes: [
    GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
    GoRoute(
      path: '/home',
      builder: (context, state) => BlocProvider(
        create: (_) => _loadContext(),
        child: MainScaffold(pushTarget: parseClubPushTarget(state.uri)),
      ),
    ),
    GoRoute(
      path: FootballPage.path,
      builder: (_, _) => const FootballPage(),
      routes: [
        GoRoute(
          path: 'convocations/:matchId',
          redirect: (_, state) =>
              int.tryParse(state.pathParameters['matchId']!) == null
              ? FootballPage.path
              : null,
          builder: (_, state) => FootballPage(
            matchId: int.parse(state.pathParameters['matchId']!),
          ),
        ),
        GoRoute(
          path: 'matches/:matchId',
          redirect: (_, state) =>
              int.tryParse(state.pathParameters['matchId']!) == null
              ? FootballPage.path
              : null,
          builder: (_, state) => FootballPage(
            matchId: int.parse(state.pathParameters['matchId']!),
            coach: true,
          ),
        ),
      ],
    ),
    GoRoute(
      path: DiveAcademyPage.path,
      builder: (context, state) => BlocProvider(
        create: (_) => _loadContext(),
        child: DiveAcademyPage(
          alerts: state.extra is ClubAlertsCubit
              ? state.extra! as ClubAlertsCubit
              : null,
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
      path: '/association-selection',
      builder: (context, state) {
        final mobileContext = state.extra as MobileContextModel;

        return AssociationSelectionPage(mobileContext: mobileContext);
      },
    ),
    GoRoute(
      path: '/covoiturage/create',
      builder: (context, state) {
        final args = _carpoolArgs(state.extra);
        return CreateCarpoolScreen(
          event: args.event,
          association: args.association,
        );
      },
    ),
    GoRoute(
      path: '/covoiturage/join',
      builder: (context, state) {
        final args = _carpoolArgs(state.extra);
        return JoinCarpoolScreen(
          event: args.event,
          association: args.association,
        );
      },
    ),

    GoRoute(
      path: '/annonce/detail',
      builder: (context, state) {
        final ad = state.extra as AdModel;
        return AdDetailPage(ad: ad);
      },
    ),
    GoRoute(
      path: '/quiz',
      builder: (context, state) => QuizPage(
        launch: state.extra is QuizLaunch ? state.extra as QuizLaunch : null,
      ),
    ),
    GoRoute(
      path: '/quiz/game',
      builder: (context, state) {
        final quiz = state.extra as MemberQuiz;
        return QuizGamePage(quiz: quiz);
      },
    ),
    GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
    GoRoute(
      path: '/forgot-password',
      builder: (_, state) => PasswordResetPage(
        initialEmail: state.extra is String ? state.extra! as String : '',
      ),
    ),
    GoRoute(
      path: '/reset-password',
      builder: (_, state) =>
          PasswordResetPage(token: state.uri.queryParameters['token'] ?? ''),
    ),
    GoRoute(
      path: '/documents',
      builder: (context, state) => DocumentsLibraryPage(
        launch: state.extra is DocumentsLibraryLaunch
            ? state.extra as DocumentsLibraryLaunch
            : null,
      ),
    ),
    GoRoute(
      path: '/payments',
      builder: (context, state) => PaymentListPage(
        club: state.extra is PaymentPageContext
            ? state.extra as PaymentPageContext
            : null,
      ),
    ),
    GoRoute(
      path: '/admin-home',
      builder: (context, state) => AdminAccessGuard(
        builder: (_, club) => HomePageAdmin(association: club),
      ),
    ),
  ],
);

ContextCubit _loadContext() {
  final storage = AuthStorage();
  return ContextCubit(
    contextApiService: MobileContextApiService(ApiClient(storage)),
    authStorage: storage,
  )..loadContext();
}

CarpoolRouteArgs _carpoolArgs(Object? extra) => extra is CarpoolRouteArgs
    ? extra
    : CarpoolRouteArgs(event: extra as NextEventModel);
