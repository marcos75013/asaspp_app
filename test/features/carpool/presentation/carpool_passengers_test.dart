import 'package:asaspp_app/core/config/api_config.dart';
import 'package:asaspp_app/core/network/api_client.dart';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/core/theme/pulse_theme.dart';
import 'package:asaspp_app/core/widgets/pulse_page_header.dart';
import 'package:asaspp_app/features/carpool/data/models/carpool_model.dart';
import 'package:asaspp_app/features/carpool/data/models/carpool_passenger.dart';
import 'package:asaspp_app/features/carpool/data/services/carpool_api_service.dart';
import 'package:asaspp_app/features/carpool/presentation/pages/join_carpool_screen.dart';
import 'package:asaspp_app/features/context/data/models/association_role.dart';
import 'package:asaspp_app/features/context/data/models/mobile_association_model.dart';
import 'package:asaspp_app/features/home/data/models/next_event_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeCarpools extends CarpoolApiService {
  FakeCarpools(this.posts) : super(ApiClient(AuthStorage()));
  final List<CarpoolModel> posts;
  int books = 0;
  int cancelled = 0;
  ({int eventId, String location, DateTime time, int seats, String? note})?
  created;

  @override
  Future<CarpoolModel> create(
    int eventId, {
    required String departureLocation,
    required DateTime departureTime,
    required int seatCount,
    String? note,
  }) async {
    created = (
      eventId: eventId,
      location: departureLocation,
      time: departureTime,
      seats: seatCount,
      note: note,
    );
    final trip = CarpoolModel(
      id: 7,
      eventId: eventId,
      creatorName: 'Mon nouveau trajet',
      departureLocation: departureLocation,
      departureTime: departureTime,
      totalSeats: seatCount,
      remainingSeats: seatCount,
      bookedByCurrentUser: false,
      ownedByCurrentUser: true,
      active: true,
      type: 'OFFER',
      note: note,
    );
    posts.add(trip);
    return trip;
  }

  @override
  Future<List<CarpoolModel>> list(int eventId) async => posts;

  @override
  Future<List<CarpoolPassenger>> passengers(int postId) async => [
    const CarpoolPassenger(id: 1, name: 'Alice Martin'),
  ];

  @override
  Future<CarpoolModel> book(int postId) async {
    books++;
    final index = posts.indexWhere((trip) => trip.id == postId);
    final trip = post(postId, posts[index].creatorName, booked: true);
    return posts[index] = trip;
  }

  @override
  Future<CarpoolModel> cancelBooking(int postId) async {
    cancelled++;
    final index = posts.indexWhere((trip) => trip.id == postId);
    return posts[index] = post(postId, posts[index].creatorName);
  }
}

CarpoolModel post(
  int id,
  String name, {
  bool own = false,
  bool booked = false,
}) => CarpoolModel(
  id: id,
  eventId: 4,
  creatorName: name,
  departureLocation: 'Gare',
  departureTime: DateTime(2099, 1, 1, 8, 30),
  totalSeats: 3,
  remainingSeats: booked ? 1 : 2,
  bookedByCurrentUser: booked,
  ownedByCurrentUser: own,
  active: true,
  type: 'OFFER',
);

final event = NextEventModel(
  id: 4,
  title: 'Sortie',
  site: 'Paris',
  startDate: DateTime(2099),
  diveType: DiveType.autre,
  message: '',
);
void main() {
  testWidgets('driver sees passengers and cannot reserve another carpool', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 880));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = FakeCarpools([
      post(1, 'Mon covoiturage', own: true),
      post(2, 'Autre conducteur'),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: JoinCarpoolScreen(event: event, api: api),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('tu ne peux pas réserver'), findsOneWidget);
    final reserve = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Réserver ma place'),
    );
    expect(reserve.onPressed, isNull);
    await tester.ensureVisible(find.text('Voir les passagers'));
    await tester.tap(find.text('Voir les passagers'));
    await tester.pumpAndSettle();
    expect(find.text('Alice Martin'), findsOneWidget);
    expect(api.books, 0);
  });
  testWidgets('a member who is not a driver can reserve', (tester) async {
    final api = FakeCarpools([post(2, 'Autre conducteur')]);
    await tester.pumpWidget(
      MaterialApp(
        home: JoinCarpoolScreen(event: event, api: api),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Réserver ma place'),
          )
          .onPressed,
      isNotNull,
    );
    expect(find.text('Voir les passagers'), findsNothing);
    Future<void> tap(String label) async {
      final button = find.text(label);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await tap('Réserver ma place');
    expect(api.books, 1);
    expect(find.text('1 place restante'), findsOneWidget);
    await tap('Annuler ma réservation');
    expect(api.cancelled, 1);
    expect(find.text('2 places restantes'), findsOneWidget);
  });
  for (final brightness in Brightness.values) {
    testWidgets(
      'shows the club header and publishes a ride in ${brightness.name}',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 840));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final tomorrow = DateTime.now().add(const Duration(days: 2));
        final start = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 18);
        final event = NextEventModel(
          id: 12,
          title: 'Sortie du club',
          site: 'Paris',
          startDate: start,
          diveType: DiveType.autre,
          message: '',
        );
        final api = FakeCarpools([]);
        const association = MobileAssociationModel(
          associationId: 7,
          associationName: 'Club Test',
          logoUrl: '/logo-covoiturage.png',
          role: AssociationRole.member,
          modules: ['CARPOOLING'],
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: PulseTheme.build(brightness),
            home: JoinCarpoolScreen(
              event: event,
              api: api,
              association: association,
            ),
          ),
        );
        await tester.pumpAndSettle();

        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        void expectClubHeader() {
          final header = find.byType(PulsePageHeader);
          expect(
            find.descendant(of: header, matching: find.text('Club Test')),
            findsOneWidget,
          );
          final logo = tester.widget<Image>(
            find.descendant(of: header, matching: find.byType(Image)),
          );
          expect(
            (logo.image as NetworkImage).url,
            const ApiConfig().resolveUrl('/logo-covoiturage.png'),
          );
        }

        expectClubHeader();
        expect(find.bySemanticsLabel('On y va ensemble ?'), findsOneWidget);
        expect(find.text('Aucun covoiturage disponible'), findsOneWidget);
        await tap(find.text('Proposer mon trajet'));
        expectClubHeader();
        expect(find.bySemanticsLabel('Je propose un trajet'), findsOneWidget);

        final publish = find.text('Publier mon trajet');
        await tap(publish);
        expect(api.created, isNull);
        expect(find.textContaining('Renseigne un lieu'), findsOneWidget);
        await tester.enterText(find.byType(TextField).at(0), 'Gare centrale');
        await tap(publish);
        expect(
          find.text('Choisis une date et une heure de départ.'),
          findsOneWidget,
        );
        await tap(find.text('Sélectionner le départ'));
        await tap(find.text('OK'));
        await tap(find.text('OK'));
        await tap(find.byTooltip('Ajouter une place'));
        await tap(find.byTooltip('Ajouter une place'));
        await tap(find.byTooltip('Retirer une place'));
        expect(find.text('2 places'), findsOneWidget);
        await tester.enterText(find.byType(TextField).at(1), 'Grand coffre');
        await tap(publish);

        expect(api.created?.eventId, 12);
        expect(api.created?.location, 'Gare centrale');
        expect(api.created?.time, start);
        expect(api.created?.seats, 2);
        expect(api.created?.note, 'Grand coffre');
        expect(find.bySemanticsLabel('On y va ensemble ?'), findsOneWidget);
        expect(find.text('Mon nouveau trajet'), findsOneWidget);
        expect(find.text('Départ de Gare centrale'), findsOneWidget);
        expect(find.textContaining('18h00'), findsOneWidget);
        expect(find.text('Grand coffre'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
