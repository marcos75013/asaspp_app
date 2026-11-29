import 'package:asaspp_app/features/home/presentation/pages/club_message_card.dart';
import 'package:asaspp_app/features/messages/data/models/mobile_message_model.dart';
import 'package:asaspp_app/features/messages/data/services/mobile_message_repository.dart';
import 'package:asaspp_app/features/messages/presentation/cubit/message_cubit.dart';
import 'package:asaspp_app/core/widgets/member_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _Messages implements MobileMessageRepository {
  @override
  Future<List<MobileMessageModel>> getPublishedMessages() async => [
    MobileMessageModel(
      id: 1,
      title: 'Premier message',
      content: 'Premier contenu complet',
      signature: 'Le bureau',
      createdAt: DateTime(2026, 11, 24),
    ),
    MobileMessageModel(
      id: 2,
      title: 'Deuxième message',
      content: 'Deuxième contenu complet',
      createdAt: DateTime(2026, 11, 23),
    ),
    MobileMessageModel(
      id: 3,
      title: 'Message plus ancien',
      content: 'Ancien contenu complet',
      createdAt: DateTime(2026, 11, 22),
    ),
  ];
}

void main() {
  test('signature réelle, signature historique et dates de publication', () {
    const source = {
      'id': 7,
      'authorFirstName': 'Alice',
      'authorLastName': 'Martin',
      'createdByAvatarUrl': '/photo-auteur',
      'createdAt': '2026-03-11T14:00:00Z',
    };
    final signed = MobileMessageModel.fromJson({
      ...source,
      'signatureMembershipId': 3,
      'signature': 'Bob Dupont',
      'signatureAvatarUrl': '/photo-signataire',
      'publishedAt': '2026-11-28T14:00:00Z',
    });
    expect(signed.displayName, 'Bob Dupont');
    expect(signed.displayAvatarUrl, '/photo-signataire');
    expect(signed.publicationDate?.month, 11);
    final noPhoto = MobileMessageModel.fromJson({
      ...source,
      'signatureMembershipId': 3,
      'signature': 'Bob Dupont',
    });
    expect(noPhoto.displayAvatarUrl, isNull);
    final legacy = MobileMessageModel.fromJson({
      ...source,
      'signature': 'Le bureau',
    });
    expect(legacy.displayName, 'Le bureau');
    expect(legacy.displayAvatarUrl, isNull);
    expect(legacy.publicationDate?.month, 3);
    final author = MobileMessageModel.fromJson(source);
    expect(author.displayName, 'Alice Martin');
    expect(author.displayAvatarUrl, '/photo-auteur');
  });
  testWidgets('Actualités affiche toutes les cartes complètes sans action', (
    tester,
  ) async {
    final cubit = MessageCubit(messageRepository: _Messages());
    addTearDown(cubit.close);
    await cubit.loadMessages();
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: const MaterialApp(home: ClubNewsPage(association: null)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MemberAvatar), findsNWidgets(3));
    expect(find.text('Message plus ancien'), findsOneWidget);
    expect(find.textContaining('24/11/2026'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Premier contenu complet')).maxLines,
      isNull,
    );
    await tester.tap(find.text('Premier message'));
    await tester.pumpAndSettle();
    expect(find.byType(ClubMessagePage), findsNothing);
  });
  testWidgets('shows only the two newest messages and opens their full text', (
    tester,
  ) async {
    final cubit = MessageCubit(messageRepository: _Messages());
    await cubit.loadMessages();
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: ClubMessageCard())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Premier message'), findsOneWidget);
    expect(find.text('Deuxième message'), findsOneWidget);
    expect(find.text('Message plus ancien'), findsNothing);
    await tester.tap(find.text('Premier message'));
    await tester.pumpAndSettle();
    expect(find.byType(ClubMessagePage), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Le bureau'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Premier contenu complet')).maxLines,
      isNull,
    );
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Deuxième message'), findsOneWidget);
    await cubit.close();
  });
}
