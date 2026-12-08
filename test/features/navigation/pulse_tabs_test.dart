import 'dart:async';
import 'package:asaspp_app/features/forum/presentation/forum_page.dart';
import 'package:asaspp_app/features/notifications/presentation/pages/club_alerts_pages.dart';
import 'package:asaspp_app/features/notifications/data/club_push_target.dart';
import 'package:asaspp_app/core/theme/pulse_appearance.dart';
import 'package:circle_nav_bar/circle_nav_bar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:asaspp_app/core/config/api_config.dart';
import 'package:asaspp_app/core/network/api_client.dart';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/core/theme/pulse_theme.dart';
import 'package:asaspp_app/core/widgets/pulse_association_header.dart';
import 'package:asaspp_app/core/widgets/pulse_gradient_heading.dart';
import 'package:asaspp_app/core/widgets/pulse_navigation_bar.dart';
import 'package:asaspp_app/core/widgets/pulse_page_header.dart';
import 'package:asaspp_app/features/association_selection/presentation/pages/association_selection_page.dart';
import 'package:asaspp_app/features/context/cubit/context_cubit.dart';
import 'package:asaspp_app/features/context/cubit/context_state.dart';
import 'package:asaspp_app/features/context/data/models/mobile_context_model.dart';
import 'package:asaspp_app/features/context/data/services/mobile_context_api_service.dart';
import 'package:asaspp_app/features/home/presentation/pages/club_message_card.dart';
import 'package:asaspp_app/features/user/presentation/pages/member_profile_page.dart';
import 'package:asaspp_app/main_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

class _DemoContext extends ContextCubit {
  _DemoContext({
    bool marketplace = true,
    bool academy = false,
    String role = 'ADMIN',
  }) : super(
         contextApiService: MobileContextApiService(ApiClient(AuthStorage())),
         authStorage: AuthStorage(),
       ) {
    emit(
      ContextState(
        status: ContextStatus.loaded,
        context: MobileContextModel.fromJson({
          'user': {'id': 1, 'firstName': 'Camille', 'lastName': 'Martin'},
          'associations': [
            {
              'id': 1,
              'name': 'Club Pulse',
              'logoUrl': '/association-test/logo.png',
              'role': role,
              'diveAcademyEnabled': academy,
              'modules': [
                'QUIZ',
                'DOCUMENT_LIBRARY',
                'EVENTS',
                'CLUB_COMMUNICATION',
                'CARPOOLING',
                'PHOTO_GALLERY',
                if (marketplace) 'MARKETPLACE',
              ],
            },
          ],
        }),
      ),
    );
  }
}

void main() {
  for (final academy in [false, true]) {
    testWidgets('La couverture Academy suit le club actif ($academy)', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final api = ApiClient(AuthStorage());
      api.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) => handler.resolve(
            Response(requestOptions: request, data: <dynamic>[]),
          ),
        ),
      );
      final cubit = _DemoContext(academy: academy);
      addTearDown(cubit.close);
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<ContextCubit>.value(
            value: cubit,
            child: MainScaffold(apiClient: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final cover = find.byKey(const ValueKey('home-academy-cover'));
      expect(cover, academy ? findsOneWidget : findsNothing);
      expect(
        find.descendant(
          of: cover,
          matching: find.text('DIVE Academy', findRichText: true),
        ),
        academy ? findsOneWidget : findsNothing,
      );
      final shortcuts = find.byKey(const PageStorageKey('home-quick-access'));
      expect(
        find.descendant(
          of: shortcuts,
          matching: find.text('DIVE Academy', findRichText: true),
        ),
        findsNothing,
      );
    });
  }

  testWidgets('le démarrage attend le club avant de montrer les raccourcis', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final api = ApiClient(AuthStorage());
    final pending = Completer<void>();
    var attempts = 0;
    api.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) async {
          if (request.path == '/api/mobile/context') {
            if (++attempts == 1) {
              await pending.future;
              handler.reject(DioException(requestOptions: request));
              return;
            }
            handler.resolve(
              Response(
                requestOptions: request,
                data: {
                  'user': {'id': 1, 'firstName': 'Camille'},
                  'associations': [
                    {
                      'id': 1,
                      'name': 'Club Pulse',
                      'modules': ['QUIZ'],
                    },
                  ],
                },
              ),
            );
            return;
          }
          handler.resolve(Response(requestOptions: request, data: <dynamic>[]));
        },
      ),
    );
    final cubit = ContextCubit(
      contextApiService: MobileContextApiService(api),
      authStorage: AuthStorage(),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<ContextCubit>.value(
          value: cubit,
          child: MainScaffold(apiClient: api),
        ),
      ),
    );
    expect(find.text('Paiements'), findsNothing);
    expect(find.byType(Image), findsNothing);
    expect(find.text('Chargement…'), findsNothing);
    unawaited(cubit.loadContext());
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(Image), findsNothing);
    expect(find.text('Chargement…'), findsOneWidget);
    expect(find.byType(PulseNavigationBar), findsNothing);
    expect(find.text('Paiements'), findsNothing);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Paiements'), findsNothing);
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Salut, Camille !'), findsOneWidget);
    expect(find.text('Paiements'), findsOneWidget);
    expect(find.text('Quiz'), findsOneWidget);
  });

  for (final (recipient, link, carpool) in [
    (1, 'talk=12&reply=7', false),
    (99, 'talk=12&reply=7', false),
    (1, 'carpoolCancellation=33', true),
    (99, 'carpoolCancellation=33', true),
  ]) {
    testWidgets(
      'ouverture push $link à froid pour le destinataire $recipient',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        FlutterSecureStorage.setMockInitialValues({});
        final api = ApiClient(AuthStorage());
        final fetched = <String>[];
        api.dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (request, handler) {
              fetched.add(request.path);
              final data = request.path == '/api/talk/topics/12'
                  ? {
                      'id': 12,
                      'forumId': 1,
                      'title': 'Sujet de la notification',
                      'body': 'Message',
                      'author': 'Camille',
                      'replyCount': 0,
                    }
                  : <Object>[];
              handler.resolve(Response(requestOptions: request, data: data));
            },
          ),
        );
        final cubit = _DemoContext();
        addTearDown(cubit.close);
        final router = GoRouter(
          initialLocation: '/home?$link&club=1&member=$recipient',
          routes: [
            GoRoute(
              path: '/home',
              builder: (_, state) => BlocProvider<ContextCubit>.value(
                value: cubit,
                child: MainScaffold(
                  apiClient: api,
                  pushTarget: parseClubPushTarget(state.uri),
                ),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        await tester.pumpAndSettle();
        expect(
          fetched.contains('/api/talk/topics/12'),
          recipient == 1 && !carpool,
        );
        final destination = find.byType(
          carpool ? ClubAlertsPage : ForumTopicPage,
        );
        if (recipient == 1) {
          expect(destination, findsOneWidget);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(destination, findsNothing);
        } else {
          expect(destination, findsNothing);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  for (final brightness in Brightness.values) {
    testWidgets('Parcours Pulse à largeur mobile en $brightness', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.runAsync(_loadCaptureFonts);
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final api = ApiClient(AuthStorage());
      Map<String, dynamic>? publishedAd;
      Map<String, dynamic>? sentFeedback;
      var newClubMessage = false;
      api.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            if (request.method == 'POST' &&
                request.path == '/api/marketplace') {
              publishedAd = {
                ...request.data as Map<String, dynamic>,
                'id': 22,
                'createdAt': '2026-11-28T12:00:00Z',
              };
              handler.resolve(
                Response(requestOptions: request, data: publishedAd),
              );
              return;
            }
            if (request.method == 'POST' &&
                request.path == '/api/mobile/feedback') {
              sentFeedback = request.data as Map<String, dynamic>;
              handler.resolve(
                Response(requestOptions: request, statusCode: 204),
              );
              return;
            }
            final Object? data = switch (request.path) {
              '/api/mobile/feedback' => {'enabled': true},
              '/api/marketplace' => [
                if (publishedAd != null) publishedAd!,
                {
                  'id': 20,
                  'type': 'SALE',
                  'title': 'Masque de plongée',
                  'description': 'Masque en bon état.',
                  'price': 25.50,
                  'authorFirstName': 'Camille',
                  'authorEmail': 'membre@example.test',
                  'images': [
                    {'url': 'https://example.test/verso.jpg', 'position': 1},
                    {'url': 'https://example.test/recto.jpg', 'position': 0},
                  ],
                  'favorite': true,
                },
                {'id': 21, 'type': 'GIFT', 'title': 'Palmes à donner'},
              ],
              '/api/carpools/cancellations' ||
              '/api/talk/followed/replies' ||
              '/api/talk/topics' ||
              '/api/talk/forums' => <dynamic>[],
              '/api/gallery' => [
                {
                  'id': 19,
                  'title': 'Sortie en fosse',
                  'outingDate': '2026-11-26',
                  'photos': [
                    {'url': '/uploads/gallery/1/19/photo-1.jpg', 'position': 0},
                    {'url': '/uploads/gallery/1/19/photo-2.jpg', 'position': 1},
                  ],
                },
                {
                  'id': 18,
                  'title': 'Album du club',
                  'outingDate': '2026-11-14',
                },
              ],
              '/api/mobile/trainings' => {
                'last': true,
                'content': [
                  {
                    'id': 51,
                    'title': 'Séance piscine',
                    'startDate': '2099-06-08T19:00:00',
                  },
                ],
              },
              '/api/mobile/trainings/51/participants' ||
              '/api/mobile/events/42/participants' => <dynamic>[],
              '/api/mobile/events' => {
                'content': [
                  {
                    'id': 42,
                    'title': 'Sortie en mer',
                    'location': 'Port du club',
                    'category': 'Mer',
                    'startDate': '2099-06-08T09:00:00',
                    'goingCount': 8,
                  },
                ],
              },
              '/api/mobile/messages' => [
                if (newClubMessage)
                  {
                    'id': 8,
                    'title': 'Nouvelle alerte du club',
                    'content': 'Le rendez-vous a été confirmé.',
                    'createdAt': '2026-11-29T12:00:00Z',
                  },
                {
                  'id': 7,
                  'title': 'Préparer la sortie',
                  'content': 'Rendez-vous au port avec votre matériel.',
                  'signature': 'Le bureau',
                  'createdAt': '2026-10-01T12:00:00Z',
                  'publishedAt': '2026-11-24T12:00:00Z',
                },
              ],
              '/api/mobile/association/about' => {
                'associationId': 1,
                'associationName': 'Club Pulse',
                'presentation': {
                  'configured': true,
                  'title': 'Qui sommes-nous',
                  'introduction':
                      'Nous réunissons les passionnés de sports nautiques.',
                  'activities': ['Plongée', 'Natation'],
                  'values': [
                    {
                      'title': 'Entraide',
                      'text': 'On avance ensemble.',
                      'icon': 'GROUP',
                    },
                  ],
                },
                'organization': {
                  'members': [
                    {'id': 5, 'name': 'Camille Martin'},
                    {'id': 6, 'name': 'Alex Dupont'},
                  ],
                  'sections': [
                    {
                      'id': 'BUREAU',
                      'title': 'Bureau',
                      'positions': [
                        {'id': 'a', 'title': 'Présidence', 'membershipId': 5},
                      ],
                    },
                    {
                      'id': 'ENCADREMENT',
                      'title': 'Moniteurs',
                      'positions': [
                        {'id': 'b', 'title': 'Encadrement', 'membershipId': 6},
                      ],
                    },
                  ],
                },
              },
              _ => null,
            };
            if (data == null) {
              handler.reject(DioException(requestOptions: request));
            } else {
              handler.resolve(Response(requestOptions: request, data: data));
            }
          },
        ),
      );
      final cubit = _DemoContext();
      addTearDown(cubit.close);
      final capture = GlobalKey();
      final appearance = PulseAppearance();
      addTearDown(appearance.dispose);
      await tester.pumpWidget(
        RepaintBoundary(
          key: capture,
          child: PulseAppearanceScope(
            appearance: appearance,
            child: MaterialApp(
              theme: PulseTheme.build(brightness),
              debugShowCheckedModeBanner: false,
              home: BlocProvider<ContextCubit>.value(
                value: cubit,
                child: MainScaffold(apiClient: api),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      void expectClubHeader({bool withBell = false}) {
        final header = find.byType(PulsePageHeader);
        expect(
          find.descendant(of: header, matching: find.text('Club Pulse')),
          findsOneWidget,
        );
        if (withBell) {
          expect(
            find.descendant(
              of: header,
              matching: find.byIcon(Icons.notifications_outlined),
            ),
            findsOneWidget,
          );
        }
        final brand = find.descendant(
          of: header,
          matching: find.byType(PulseAssociationHeader),
        );
        final logoFinder = find.descendant(
          of: brand,
          matching: find.byType(Image),
        );
        final logo = tester.widget<Image>(logoFinder);
        expect(tester.getSize(logoFinder), const Size.square(64));
        expect(
          (logo.image as NetworkImage).url,
          const ApiConfig().resolveUrl('/association-test/logo.png'),
        );
      }

      expect(find.bySemanticsLabel('Salut, Camille !'), findsOneWidget);
      expectClubHeader();
      expect(find.byTooltip('Ouvrir le menu'), findsNothing);
      expect(
        tester
            .widgetList<Scaffold>(find.byType(Scaffold))
            .every((s) => s.drawer == null),
        isTrue,
      );
      expect(find.byTooltip('Mon profil'), findsOneWidget);
      final profileButton = find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == 'Mon profil',
      );
      expect(tester.widget<IconButton>(profileButton).style, isNull);
      final profileAvatar = find.descendant(
        of: profileButton,
        matching: find.byType(CircleAvatar),
      );
      expect(tester.getSize(profileAvatar), const Size.square(36));
      expect(tester.takeException(), isNull);
      expect(find.text('Sortie en mer'), findsOneWidget);
      expect(find.text('Proposer un trajet'), findsNothing);
      expect(find.text('Voir les trajets'), findsNothing);
      void expectSelection(int tab, String label) {
        final bar = tester.getRect(find.byType(CircleNavBar));
        final circleFinder = find.byType(AssociationNavigationIcon);
        final circle = tester.getRect(circleFinder);
        expect(tester.getSize(circleFinder), const Size.square(72));
        expect(
          circle.center.dx,
          closeTo(bar.left + bar.width * (tab + .5) / 5, 1),
        );
        final selectedLabel = find.descendant(
          of: find.byType(PulseNavigationBar),
          matching: find.text(label),
        );
        expect(tester.widget<Text>(selectedLabel).style?.fontSize, 10);
        expect(tester.getRect(selectedLabel).top, greaterThan(circle.bottom));
      }

      expectSelection(0, 'Accueil');
      await _capture(tester, capture, 'accueil-${brightness.name}');
      final quickAccess = find.byKey(const PageStorageKey('home-quick-access'));
      final aboutShortcut = find.descendant(
        of: quickAccess,
        matching: find.text('Qui sommes-nous'),
      );
      expect(
        find.descendant(of: quickAccess, matching: find.text('Galerie photo')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: quickAccess, matching: find.text('Discussions')),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Accès rapides'));
      await tester.ensureVisible(aboutShortcut);
      await tester.pumpAndSettle();
      await tester.tap(aboutShortcut);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Qui sommes-nous'), findsOneWidget);
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Préparer la sortie'),
        160,
        scrollable: find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .first,
      );
      expect(find.text('Préparer la sortie'), findsOneWidget);
      await _capture(tester, capture, 'accueil-actualites-${brightness.name}');
      final seeAll = find.widgetWithText(TextButton, 'Tout voir');
      await tester.ensureVisible(seeAll);
      await tester.tap(seeAll);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Les actualités du club'), findsOneWidget);
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();

      final forumLink = find.widgetWithText(TextButton, 'Forum');
      await tester.scrollUntilVisible(
        forumLink,
        160,
        scrollable: find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tester.tap(forumLink);
      await tester.pumpAndSettle();
      expect(find.text('Espaces de discussion'), findsOneWidget);
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agenda'));
      await tester.pumpAndSettle();
      expectSelection(1, 'Agenda');
      expectClubHeader();
      expect(find.bySemanticsLabel('Ton agenda'), findsOneWidget);
      await tester.tap(find.text('Sortie en mer'));
      await tester.pumpAndSettle();
      expect(find.text('Proposer un trajet'), findsOneWidget);
      expect(find.text('Voir les trajets'), findsOneWidget);
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Séance piscine'));
      await tester.pumpAndSettle();
      expect(find.text('Participants'), findsOneWidget);
      expectClubHeader();
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      expect(find.text('Séance piscine'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Salut, Camille !'), findsOneWidget);
      await tester.tap(find.text('Services'));
      await tester.pumpAndSettle();
      expect(find.text('Apprendre et progresser'), findsOneWidget);
      expect(find.text('Vie pratique'), findsOneWidget);
      expectSelection(3, 'Services');
      expectClubHeader();
      expect(find.bySemanticsLabel('À toi de jouer.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      final feedback = find.text('Donner ton avis');
      await tester.ensureVisible(feedback);
      await tester.tap(feedback);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Envoyer'));
      await tester.pumpAndSettle();
      expect(find.text('Écris un message avant de l’envoyer.'), findsOneWidget);
      final dialog = find.byType(AlertDialog);
      await tester.enterText(
        find.descendant(of: dialog, matching: find.byType(TextFormField)),
        'Le bouton retour reste bloqué.',
      );
      await tester.tap(find.text('Envoyer'));
      await tester.pumpAndSettle();
      expect(sentFeedback, {
        'kind': 'BUG',
        'message': 'Le bouton retour reste bloqué.',
      });
      expect(find.text('Merci, ton retour a été envoyé.'), findsOneWidget);
      await _capture(tester, capture, 'services-${brightness.name}');
      final navigationBar = find.byType(PulseNavigationBar);
      Finder tab(String label) =>
          find.descendant(of: navigationBar, matching: find.text(label));
      await tester.tap(tab('Club'));
      await tester.pumpAndSettle();
      expectSelection(2, 'Club');
      expectClubHeader();
      expect(find.bySemanticsLabel('La vie du club'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Annonces'), findsNothing);
      expect(find.text('À la une'), findsNothing);
      expect(find.text('Préparer la sortie'), findsNothing);
      await tester.tap(find.text('Actualités'));
      await tester.pumpAndSettle();
      expect(find.byType(ClubNewsPage), findsOneWidget);
      expect(find.textContaining('24/11/2026'), findsOneWidget);
      final content = find.text('Rendez-vous au port avec votre matériel.');
      expect(tester.widget<Text>(content).maxLines, isNull);
      await tester.tap(find.text('Préparer la sortie'));
      await tester.pumpAndSettle();
      expect(find.byType(ClubMessagePage), findsNothing);
      expect(find.text('Le bureau'), findsOneWidget);
      await _capture(tester, capture, 'actualites-${brightness.name}');
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Galerie'));
      await tester.tap(find.text('Galerie'));
      await tester.pumpAndSettle();
      expectClubHeader(withBell: true);
      expect(find.bySemanticsLabel('Nos souvenirs'), findsOneWidget);
      expect(find.text('2 albums'), findsOneWidget);
      await _capture(tester, capture, 'galerie-${brightness.name}');
      await tester.enterText(find.byType(TextField), 'introuvable');
      await tester.pumpAndSettle();
      expect(
        find.text('Aucun album ne correspond aux filtres.'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Réinitialiser les filtres'));
      await tester.pumpAndSettle();
      expect(find.text('Sortie en fosse'), findsOneWidget);
      await tester.tap(find.text('Sortie en fosse'));
      await tester.pumpAndSettle();
      expect(find.text('Les meilleurs moments'), findsOneWidget);
      expectClubHeader(withBell: true);
      expect(find.text('2 photos'), findsOneWidget);
      final imageUrls = tester
          .widgetList<Image>(find.byType(Image))
          .map((image) => image.image)
          .whereType<NetworkImage>()
          .map((image) => Uri.parse(image.url).path)
          .where((path) => path.startsWith('/uploads/gallery'))
          .toList();
      expect(
        imageUrls,
        unorderedEquals([
          '/uploads/gallery-preview/1/19/photo-1.jpg/preview',
          '/uploads/gallery-preview/1/19/photo-1.jpg/thumb',
          '/uploads/gallery-preview/1/19/photo-2.jpg/thumb',
        ]),
      );
      await _capture(tester, capture, 'album-${brightness.name}');
      await tester.tap(find.bySemanticsLabel('Ouvrir la photo 2'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      final fullScreen = find.byType(PhotoView);
      String currentPhoto() =>
          (tester.widget<PhotoView>(fullScreen).imageProvider as NetworkImage)
              .url;
      expect(
        currentPhoto(),
        endsWith('/gallery-preview/1/19/photo-2.jpg/preview'),
      );
      await tester.drag(find.byType(PhotoViewGallery), const Offset(310, 0));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      expect(
        currentPhoto(),
        endsWith('/gallery-preview/1/19/photo-1.jpg/preview'),
      );
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Les meilleurs moments'), findsOneWidget);
      await tester.tap(find.byTooltip('Retour à la galerie'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Album du club'));
      await tester.pumpAndSettle();
      expect(find.text('Aucune photo dans cet album.'), findsOneWidget);
      await tester.tap(find.byTooltip('Retour à la galerie'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Retour au club'));
      await tester.pumpAndSettle();
      await tester.tap(tab('Annonces'));
      await tester.pumpAndSettle();
      expectSelection(4, 'Annonces');
      expect(find.byTooltip('Retour au club'), findsNothing);
      expectClubHeader(withBell: true);
      expect(find.bySemanticsLabel('Lebon courant'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PulseGradientHeading),
          matching: find.byType(ShaderMask),
        ),
        findsOneWidget,
      );
      expect(find.text('Dernières annonces'), findsOneWidget);
      expect(find.text('Palmes à donner'), findsOneWidget);
      expect(find.text('Publier une annonce'), findsOneWidget);
      await _capture(tester, capture, 'annonces-${brightness.name}');
      await tester.tap(find.text('Favoris'));
      await tester.pumpAndSettle();
      expect(find.text('Palmes à donner'), findsNothing);
      await tester.tap(find.text('Masque de plongée'));
      await tester.pumpAndSettle();
      expect(find.text('25,50 €'), findsOneWidget);
      expect(find.text('Le vendeur'), findsOneWidget);
      expectClubHeader(withBell: true);
      expect(find.text('1 / 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Photo suivante'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      await tester.tapAt(tester.getCenter(find.byType(PageView)));
      await tester.pumpAndSettle();
      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      final center = tester.getCenter(find.byType(InteractiveViewer));
      final left = await tester.startGesture(
        center - const Offset(25, 0),
        pointer: 1,
      );
      final right = await tester.startGesture(
        center + const Offset(25, 0),
        pointer: 2,
      );
      await left.moveBy(const Offset(-90, 0));
      await right.moveBy(const Offset(90, 0));
      await left.up();
      await right.up();
      await tester.pumpAndSettle();
      expect(
        viewer.transformationController!.value.getMaxScaleOnAxis(),
        greaterThan(1),
      );
      Future<void> dragFullScreenPhoto(Offset distance) async {
        await tester.drag(find.byType(InteractiveViewer), distance);
        await tester.pumpAndSettle();
      }

      expect(find.text('2 / 2'), findsOneWidget);
      final beforePan = viewer.transformationController!.value
          .getTranslation()
          .x;
      await dragFullScreenPhoto(const Offset(150, 0));
      expect(find.text('2 / 2'), findsOneWidget);
      expect(
        viewer.transformationController!.value.getTranslation().x,
        isNot(beforePan),
      );

      await tester.tap(find.byTooltip('Réinitialiser le zoom'));
      await tester.pumpAndSettle();
      await dragFullScreenPhoto(const Offset(150, 0));
      expect(find.text('1 / 2'), findsOneWidget);
      expect(viewer.transformationController!.value.getMaxScaleOnAxis(), 1);
      await dragFullScreenPhoto(const Offset(150, 0));
      expect(find.text('1 / 2'), findsOneWidget);
      await dragFullScreenPhoto(const Offset(-90, 150));
      expect(find.text('1 / 2'), findsOneWidget);
      await dragFullScreenPhoto(const Offset(-150, 0));
      expect(find.text('2 / 2'), findsOneWidget);

      await tester.tap(find.byTooltip('Photo précédente en plein écran'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Photo suivante en plein écran'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Fermer le plein écran'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      await tester.drag(find.byType(PageView), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      await _capture(tester, capture, 'annonce-${brightness.name}');
      await tester.ensureVisible(find.text('Contacter le vendeur'));
      await tester.tap(find.text('Contacter le vendeur'));
      await tester.pumpAndSettle();
      expect(find.text('membre@example.test'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Retour aux annonces'));
      await tester.pumpAndSettle();
      expect(find.text('Palmes à donner'), findsNothing);
      await tester.tap(find.text('Tous'));
      await tester.pumpAndSettle();
      expect(find.text('Palmes à donner'), findsOneWidget);
      await tester.tap(find.text('Publier une annonce'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Nouvelle annonce'), findsOneWidget);
      expectClubHeader();
      await _capture(tester, capture, 'publication-${brightness.name}');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Don'));
      await tester.pumpAndSettle();
      expect(find.text('Prix (€)'), findsNothing);
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Nouvelle annonce test',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Description de test',
      );
      await tester.ensureVisible(find.text('Publier mon annonce'));
      await tester.tap(find.text('Publier mon annonce'));
      await tester.pumpAndSettle();
      expect(publishedAd?['price'], 0);
      expect(find.text('Nouvelle annonce test'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(tab('Club'));
      await tester.pumpAndSettle();
      expect(find.text('À la une'), findsNothing);
      await _capture(tester, capture, 'club-${brightness.name}');
      await tester.tap(find.text('Qui sommes-nous'));
      await tester.pumpAndSettle();
      expectClubHeader();
      expect(find.bySemanticsLabel('Qui sommes-nous'), findsOneWidget);
      expect(find.text('Bureau'), findsOneWidget);
      expect(find.text('Camille Martin'), findsOneWidget);
      await _capture(tester, capture, 'presentation-${brightness.name}');
      await tester.ensureVisible(find.text('Moniteurs'));
      await tester.tap(find.text('Moniteurs'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Alex Dupont'));
      expect(find.text('Moniteurs'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _capture(tester, capture, 'organigramme-${brightness.name}');
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      await tester.tap(tab('Annonces'));
      await tester.pumpAndSettle();
      expectSelection(4, 'Annonces');
      expectClubHeader();
      expect(find.bySemanticsLabel('Lebon courant'), findsOneWidget);
      expect(find.text('Nouvelle annonce test'), findsOneWidget);

      await tester.tap(find.byTooltip('Mon profil'));
      await tester.pumpAndSettle();
      expectClubHeader();
      final profileName = tester.widget<Text>(find.text('Camille'));
      expect(
        profileName.style?.color,
        PulseTheme.build(brightness).colorScheme.onSurface,
      );
      expect(tester.getSize(find.byType(CircleAvatar)), const Size.square(80));
      expect(find.text('Administrateur'), findsOneWidget);
      expect(find.text('Mes associations'), findsOneWidget);
      expect(find.text('Apparence'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Notifications'), findsOneWidget);
      expect(navigationBar, findsNothing);
      expect(tester.takeException(), isNull);
      await _capture(tester, capture, 'profil-${brightness.name}');
      await tester.tap(find.text('Apparence'));
      await tester.pumpAndSettle();
      for (final label in ['Clair', 'Sombre', 'Système']) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Notifications'));
      await tester.pumpAndSettle();
      final trainingPreference = find.widgetWithText(
        SwitchListTile,
        'Entraînements',
      );
      expect(tester.widget<SwitchListTile>(trainingPreference).value, isTrue);
      await tester.tap(trainingPreference);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(trainingPreference).value, isFalse);
      await tester.tap(trainingPreference);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Espace administrateur'), 120);
      final adminCard = find.ancestor(
        of: find.text('Espace administrateur'),
        matching: find.byType(Card),
      );
      expect(
        tester.widget<Card>(adminCard).color,
        brightness == Brightness.dark
            ? const Color(0xFF33264B)
            : const Color(0xFFF1E9FF),
      );
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      expectSelection(4, 'Annonces');
      expect(find.text('Publier une annonce'), findsOneWidget);

      newClubMessage = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Notifications (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Tout marquer comme lu'), findsOneWidget);
      final accents = <Color>{};
      for (final icon in [
        Icons.campaign_outlined,
        Icons.event_outlined,
        Icons.fitness_center_outlined,
      ]) {
        accents.add(tester.widget<Icon>(find.byIcon(icon).first).color!);
      }
      expect(accents, hasLength(3));
      await _capture(tester, capture, 'alertes-${brightness.name}');
      await tester.tap(find.text('Nouvelle alerte du club'));
      await tester.pumpAndSettle();
      expect(find.byType(ClubMessagePage), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Le rendez-vous a été confirmé.'), findsOneWidget);
      await _capture(tester, capture, 'message-${brightness.name}');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Tout marquer comme lu'), findsNothing);
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Nouvelle alerte du club'),
          matching: find.byTooltip('Effacer l’alerte'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nouvelle alerte du club'), findsNothing);
      expect(find.text('Préparer la sortie'), findsOneWidget);
      await tester.tap(find.text('Tout effacer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(find.text('Préparer la sortie'), findsOneWidget);
      await tester.tap(find.text('Tout effacer'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Tout effacer'));
      await tester.pumpAndSettle();
      expect(find.text('Aucune alerte pour le moment.'), findsOneWidget);
      expect(find.byTooltip('Effacer l’alerte'), findsNothing);
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Notifications'), findsOneWidget);
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();
      expect(find.text('Aucune alerte pour le moment.'), findsOneWidget);
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expectSelection(0, 'Accueil');
    });
  }
  testWidgets('opens and returns from the association list with one club', (
    tester,
  ) async {
    final cubit = _DemoContext(role: 'MEMBER');
    addTearDown(cubit.close);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const MemberProfilePage()),
        GoRoute(
          path: '/association-selection',
          builder: (_, state) => AssociationSelectionPage(
            mobileContext: state.extra! as MobileContextModel,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      BlocProvider<ContextCubit>.value(
        value: cubit,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Espace administrateur'), findsNothing);
    await tester.tap(find.text('Mes associations'));
    await tester.pumpAndSettle();
    expect(find.byType(AssociationSelectionPage), findsOneWidget);
    expect(find.text('Club Pulse'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(MemberProfilePage), findsOneWidget);
  });

  testWidgets('does not load listings when the club disables the module', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final cubit = _DemoContext(marketplace: false);
    addTearDown(cubit.close);
    final api = ApiClient(AuthStorage());
    final requests = <String>[];
    api.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          requests.add(request.path);
          handler.resolve(
            Response(
              requestOptions: request,
              data: request.path == '/api/mobile/events'
                  ? {'content': []}
                  : <dynamic>[],
            ),
          );
        },
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<ContextCubit>.value(
          value: cubit,
          child: MainScaffold(apiClient: api),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annonces'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Les annonces ne sont pas disponibles'),
      findsOneWidget,
    );
    expect(find.text('Publier une annonce'), findsNothing);
    expect(find.byTooltip('Mon profil'), findsOneWidget);
    expect(requests, isNot(contains('/api/marketplace')));
  });
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  const output = String.fromEnvironment('PULSE_CAPTURE_DIR');
  if (output.isEmpty) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    try {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await File('$output/$name.png').writeAsBytes(png.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

Future<void> _loadCaptureFonts() async {
  for (final (family, path) in [
    ('Roboto', const String.fromEnvironment('PULSE_TEXT_FONT')),
    ('MaterialIcons', const String.fromEnvironment('PULSE_ICON_FONT')),
  ]) {
    if (path.isEmpty) continue;
    final bytes = await File(path).readAsBytes();
    await (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}
