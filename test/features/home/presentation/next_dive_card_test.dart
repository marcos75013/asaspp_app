import 'package:asaspp_app/features/events/presentation/pages/event_discussion_page.dart';
import 'package:asaspp_app/core/theme/pulse_theme.dart';
import 'package:asaspp_app/features/home/data/models/next_event_model.dart';
import 'package:asaspp_app/features/home/data/services/mobile_event_repository.dart';
import 'package:asaspp_app/features/home/presentation/cubit/home_cubit.dart';
import 'package:asaspp_app/features/home/presentation/cubit/home_state.dart';
import 'package:asaspp_app/features/home/presentation/pages/next_dive_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _EventRepository implements MobileEventRepository {
  NextEventModel event = NextEventModel(
    id: 7,
    title: 'Sortie du club',
    site: '',
    startDate: DateTime(2027, 2, 12),
    diveType: DiveType.autre,
    message: '',
  );

  @override
  Future<List<NextEventModel>> getFutureEvents() async => [event];

  @override
  Future<NextEventModel> setParticipation(
    int eventId,
    ParticipationStatus status,
  ) async {
    expect(eventId, event.id);
    event = event.copyWith(participation: status);
    return event;
  }
}

void main() {
  testWidgets('shows the event title, location and readable date', (
    tester,
  ) async {
    final event = NextEventModel(
      id: 7,
      title: 'NIOLON 2027',
      site: 'Niolon UCPA',
      startDate: DateTime(2027, 2, 12, 15, 11),
      diveType: DiveType.stage,
      message: 'Stage N2 et N3',
      category: 'Stage',
      goingCount: 2,
      capacity: 12,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 390,
              height: 340,
              child: NextDiveCard(event: event),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('NIOLON 2027'), findsOneWidget);
    expect(find.text('STAGE'), findsOneWidget);
    expect(find.text('2 participant(s)'), findsOneWidget);
    expect(find.text('Niolon UCPA'), findsOneWidget);
    final dateText = tester.widget<Text>(find.text(event.date));
    expect(dateText.style?.color, Colors.white);
    expect(find.text(event.time), findsOneWidget);
    await tester.tap(find.text(event.title));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Stage N2 et N3'), findsOneWidget);
    expect(find.text('Capacité · 12 places'), findsOneWidget);
    expect(find.text('Discussion de l’événement'), findsOneWidget);
    expect(find.text('Participants'), findsOneWidget);
    await tester.tap(find.text('Discussion de l’événement'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      tester
          .widget<EventDiscussionPage>(find.byType(EventDiscussionPage))
          .eventId,
      event.id,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(EventDiscussionPage),
        matching: find.byTooltip('Retour'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Participants'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'only the saved event response is colored in ${brightness.name}',
      (tester) async {
        const responses = [
          ('Je viens', ParticipationStatus.going, Color(0xFF43CB7A)),
          ('Peut-être', ParticipationStatus.maybe, Color(0xFFFFD05B)),
          ('Non', ParticipationStatus.notGoing, Color(0xFFFF717B)),
        ];
        final theme = PulseTheme.build(brightness);
        final repository = _EventRepository();
        final cubit = HomeCubit(eventRepository: repository);
        addTearDown(cubit.close);
        await cubit.loadEvents();

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: BlocProvider.value(
              value: cubit,
              child: Scaffold(
                body: BlocBuilder<HomeCubit, HomeState>(
                  builder: (context, state) =>
                      NextDiveCard(event: state.nextEvents.single),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        void expectResponse(ParticipationStatus status) {
          for (final (label, response, color) in responses) {
            final button = find.widgetWithText(OutlinedButton, label);
            final selected = response == status;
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
            expect(
              tester
                  .widget<OutlinedButton>(button)
                  .style
                  ?.backgroundColor
                  ?.resolve({}),
              selected ? color : theme.colorScheme.surface,
            );
          }
        }

        expectResponse(ParticipationStatus.none);
        for (final (label, response, _) in responses) {
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
          expect(repository.event.participation, response);
          expectResponse(response);
        }

        await cubit.loadEvents();
        await tester.pumpAndSettle();
        expectResponse(ParticipationStatus.notGoing);
      },
    );
  }
}
