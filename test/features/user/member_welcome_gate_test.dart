import 'package:asaspp_app/core/network/api_client.dart';
import 'package:asaspp_app/core/storage/auth_storage.dart';
import 'package:asaspp_app/features/context/cubit/context_cubit.dart';
import 'package:asaspp_app/features/context/cubit/context_state.dart';
import 'package:asaspp_app/features/context/data/models/mobile_context_model.dart';
import 'package:asaspp_app/features/context/data/models/mobile_user_model.dart';
import 'package:asaspp_app/features/context/data/services/mobile_context_api_service.dart';
import 'package:asaspp_app/features/user/data/services/mobile_profile_api_service.dart';
import 'package:asaspp_app/features/user/presentation/pages/member_welcome_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemberContext extends ContextCubit {
  _MemberContext(ApiClient client, MobileUserModel member)
    : super(
        contextApiService: MobileContextApiService(client),
        authStorage: AuthStorage(),
      ) {
    emit(
      ContextState(
        status: ContextStatus.loaded,
        context: MobileContextModel(user: member, associations: const []),
      ),
    );
  }
}

class _Profiles extends MobileProfileApiService {
  _Profiles(super.client);

  int deferred = 0;
  int birthdayChecks = 0;
  List<({String name, String? avatarUrl})> greetings = [
    (name: 'Camille', avatarUrl: null),
  ];
  String? savedPhone;
  DateTime? savedBirthDate;
  bool? savedConsent;

  @override
  Future<MobileUserModel> deferSetup() async {
    deferred++;
    return _member();
  }

  @override
  Future<MobileUserModel> updateProfile({
    required String email,
    required String phone,
    String? currentPassword,
    DateTime? birthDate,
    bool? shareBirthday,
  }) async {
    savedPhone = phone;
    savedBirthDate = birthDate;
    savedConsent = shareBirthday;
    return _member();
  }

  @override
  Future<List<({String name, String? avatarUrl})>>
  claimBirthdayGreetings() async {
    birthdayChecks++;
    return greetings;
  }
}

MobileUserModel _member({bool pending = false, DateTime? birthDate}) =>
    MobileUserModel(
      id: 8,
      email: 'membre@example.test',
      firstName: 'Alex',
      lastName: 'Martin',
      birthDate: birthDate,
      profileSetupPending: pending,
    );

Future<_Profiles> _mount(
  WidgetTester tester,
  MobileUserModel member,
  ThemeData theme, {
  Size screen = const Size(390, 844),
  bool reducedMotion = false,
  List<({String name, String? avatarUrl})>? greetings,
}) async {
  await tester.binding.setSurfaceSize(screen);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final client = ApiClient(AuthStorage());
  final cubit = _MemberContext(client, member);
  addTearDown(cubit.close);
  final profiles = _Profiles(client);
  if (greetings != null) profiles.greetings = greetings;

  await tester.pumpWidget(
    BlocProvider<ContextCubit>.value(
      value: cubit,
      child: MaterialApp(
        theme: theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reducedMotion),
          child: child!,
        ),
        home: BlocBuilder<ContextCubit, ContextState>(
          builder: (_, state) => MemberWelcomeGate(
            user: state.context!.user,
            service: profiles,
            enabled: true,
            child: const Scaffold(body: Text('Accueil du club')),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return profiles;
}

void main() {
  testWidgets('affiche plusieurs anniversaires sur un petit écran', (
    tester,
  ) async {
    await _mount(
      tester,
      _member(),
      ThemeData.light(),
      screen: const Size(320, 568),
      reducedMotion: true,
      greetings: [
        (name: 'Camille', avatarUrl: null),
        (name: 'Sacha', avatarUrl: null),
      ],
    );
    expect(find.text('Camille'), findsOneWidget);
    expect(find.text('Sacha'), findsOneWidget);
    expect(
      find.text('Tout le club vous souhaite une très belle journée !'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Continuer'));
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    expect(find.text('Accueil du club'), findsOneWidget);
  });

  testWidgets('diffère la saisie et ne rejoue pas le souhait dans la journée', (
    tester,
  ) async {
    final service = await _mount(
      tester,
      _member(pending: true),
      ThemeData.dark(),
    );
    expect(find.text('Complète ton profil'), findsOneWidget);
    expect(find.text('Choisir une photo'), findsOneWidget);
    expect(find.bySemanticsLabel('Joyeux anniversaire !'), findsNothing);

    await tester.tap(find.text('Plus tard'));
    await tester.pumpAndSettle();
    expect(service.deferred, 1);
    expect(find.text('Complète ton profil'), findsNothing);
    expect(find.bySemanticsLabel('Joyeux anniversaire !'), findsOneWidget);
    expect(find.text('Camille'), findsOneWidget);

    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(service.birthdayChecks, 1);
    expect(find.bySemanticsLabel('Joyeux anniversaire !'), findsNothing);
  });

  testWidgets('enregistre le téléphone, la date et le choix de partage', (
    tester,
  ) async {
    final birthDate = DateTime(2001, 5, 14);
    final service = await _mount(
      tester,
      _member(pending: true, birthDate: birthDate),
      ThemeData.light(),
    );
    await tester.enterText(find.byType(TextFormField), '0612345678');
    final toggle = find.byType(SwitchListTile);
    await tester.ensureVisible(toggle);
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();

    expect(service.savedPhone, '0612345678');
    expect(service.savedBirthDate, birthDate);
    expect(service.savedConsent, isTrue);
    expect(find.text('Complète ton profil'), findsNothing);
  });
}
