import 'package:asaspp_app/core/widgets/member_avatar.dart';
import 'package:asaspp_app/core/widgets/pulse_chat.dart';
import 'package:asaspp_app/features/context/data/models/association_role.dart';
import 'package:asaspp_app/features/context/data/models/mobile_association_model.dart';
import 'package:asaspp_app/features/forum/data/forum_repository.dart';
import 'package:asaspp_app/features/forum/presentation/forum_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Forum extends ForumRepository {
  _Forum() : super(7);
  final entries = <ForumSpace>[];
  final items = <Json>[];
  final messages = <ForumPost>[];
  final filters = <String>[];
  bool failSubmit = false;
  static const date = '2026-11-29T10:00:00Z';
  @override
  Future<List<ForumSpace>> spaces() async => List.of(entries);
  @override
  Future<ForumSpace> createSpace({
    required String name,
    required String description,
    required String color,
    required String icon,
    required String visibility,
    required String publishing,
  }) async {
    final f = ForumSpace.fromJson({
      'id': entries.length + 1,
      'name': name,
      'description': description,
      'color': color,
      'icon': icon,
      'visibility': visibility,
      'publishing': publishing,
      'canPost': true,
    });
    entries.add(f);
    return f;
  }

  @override
  Future<List<ForumTopic>> topics({
    int? forumId,
    String query = '',
    String filter = 'recent',
    required int page,
  }) async {
    filters.add(filter);
    return items
        .where(
          (t) =>
              (forumId == null || t['forumId'] == forumId) &&
              (t['title'] as String).contains(query),
        )
        .map(ForumTopic.fromJson)
        .toList();
  }

  @override
  Future<ForumTopic> createTopic(
    int forumId,
    String title,
    String body,
    List<String> photos,
  ) async {
    if (failSubmit) throw Exception('offline');
    final t = {
      'id': 1,
      'forumId': forumId,
      'title': title,
      'body': body,
      'author': 'Alex',
      'createdAt': date,
      'own': true,
      'canPost': true,
      'canEdit': true,
    };
    items.add(t);
    return ForumTopic.fromJson(t);
  }

  @override
  Future<ForumTopic> topic(int id) async => ForumTopic.fromJson(items.single);
  @override
  Future<List<ForumPost>> replies(int id, int page) async => List.of(messages);
  @override
  Future<ForumTopic> follow(int id, bool following) async {
    items.single['following'] = following;
    return topic(id);
  }

  @override
  Future<void> respond(int id, String body) async {
    messages.add(
      ForumPost.fromJson({
        'id': 2,
        'body': body,
        'author': 'Alex',
        'createdAt': date,
        'own': true,
      }),
    );
    items.single['replyCount'] = messages.length;
  }
}

Future<void> _open(
  WidgetTester tester,
  _Forum repo,
  Brightness theme,
  AssociationRole role,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: theme),
      home: ForumPage(
        association: MobileAssociationModel(
          associationId: 7,
          associationName: 'Club test',
          role: role,
          modules: const [],
        ),
        repository: repo,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder field(String label) => find.byWidgetPredicate(
  (w) => w is TextField && w.decoration?.labelText == label,
);

void main() {
  for (final theme in Brightness.values) {
    testWidgets(
      'Forum $theme : espace, discussion, réponse, suivi, recherche, retours',
      (tester) async {
        final repo = _Forum();
        await _open(tester, repo, theme, AssociationRole.admin);
        await tap(tester, find.text('+ Créer un forum'));
        await tester.enterText(field('Nom du forum'), 'Entraide');
        await tester.enterText(field('Description'), 'Les conseils du club.');
        await tap(tester, find.byTooltip('Voyage'));
        await tap(tester, find.text('Créer mon forum'));
        expect(repo.entries.single.icon, 'plane');
        await tap(tester, find.text('Entraide'));
        expect(find.text('Les conseils du club.'), findsOneWidget);
        await tap(tester, find.text('Sans réponse'));
        expect(repo.filters.last, 'unanswered');
        await tap(tester, find.text('+ Nouveau sujet'));
        await tap(tester, find.text('Publier ma discussion'));
        expect(find.text('Ce champ est obligatoire.'), findsNWidgets(2));
        await tester.ensureVisible(field('Titre de la discussion'));
        await tester.enterText(
          field('Titre de la discussion'),
          'Préparer la sortie',
        );
        await tester.enterText(field('Ton message'), 'Quelle heure ?');
        repo.failSubmit = true;
        await tap(tester, find.text('Publier ma discussion'));
        expect(
          find.text('Impossible de publier la discussion. Réessaie.'),
          findsOneWidget,
        );
        repo.messages.add(
          ForumPost.fromJson({
            'id': 3,
            'author': 'Camille',
            'authorAvatarUrl': '/photos/camille.jpg',
            'body': 'Je viens aussi.',
            'createdAt': _Forum.date,
          }),
        );
        repo.failSubmit = false;
        await tap(tester, find.text('Publier ma discussion'));
        expect(repo.items.single['forumId'], 1);
        expect(find.text('Quelle heure ?'), findsOneWidget);
        await tap(tester, find.text('Suivre'));
        expect(find.text('Ne plus suivre'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'Rendez-vous à 10h.');
        await tester.pump();
        final editor = tester
            .widget<TextField>(find.byType(TextField))
            .controller!;
        final draft = editor.value;
        repo.messages.add(
          ForumPost.fromJson({
            'id': 4,
            'body': 'À demain',
            'author': 'Sam',
            'createdAt': _Forum.date,
          }),
        );
        repo.items.single['replyCount'] = repo.messages.length;
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(find.text('À demain'), findsOneWidget);
        expect(editor.value, draft);
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller,
          same(editor),
        );
        await tap(tester, find.byTooltip('Envoyer'));
        expect(find.text('3 réponses'), findsOneWidget);
        final own = find.text('Rendez-vous à 10h.');
        final other = find.text('Je viens aussi.');
        await tester.ensureVisible(own);
        expect(
          tester.getCenter(own).dx,
          greaterThan(tester.getCenter(other).dx),
        );
        expect(
          tester.getCenter(own).dy,
          greaterThan(tester.getCenter(other).dy),
        );
        for (final (body, name, url) in [
          (other, 'Camille', '/photos/camille.jpg'),
          (own, 'Alex', null),
        ]) {
          final bubble = find.ancestor(
            of: body,
            matching: find.byType(PulseChatBubble),
          );
          final avatar = find.descendant(
            of: bubble,
            matching: find.byType(MemberAvatar),
          );
          expect(tester.widget<MemberAvatar>(avatar).url, url);
          expect(
            tester.getCenter(avatar).dx,
            lessThan(
              tester
                  .getCenter(
                    find.descendant(of: bubble, matching: find.text(name)),
                  )
                  .dx,
            ),
          );
        }
        expect(find.text('Rendez-vous à 10h.'), findsOneWidget);
        await tap(tester, find.byTooltip('Retour'));
        await tester.pumpAndSettle();
        expect(find.text('+ Nouveau sujet'), findsOneWidget);
        await tap(tester, find.byTooltip('Retour'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Préparer');
        await tester.pump(const Duration(milliseconds: 320));
        await tester.pumpAndSettle();
        expect(find.text('Préparer la sortie'), findsOneWidget);
      },
    );
  }
  testWidgets(
    'Un membre voit un forum en lecture seule sans outils administrateur',
    (tester) async {
      final repo = _Forum()
        ..entries.add(
          ForumSpace.fromJson({
            'id': 1,
            'name': 'Annonces du bureau',
            'canPost': false,
          }),
        );
      await _open(tester, repo, Brightness.light, AssociationRole.member);
      expect(find.text('+ Créer un forum'), findsNothing);
      expect(find.text('+ Lancer une discussion'), findsNothing);
      await tap(tester, find.text('Annonces du bureau'));
      expect(find.text('+ Nouveau sujet'), findsNothing);
      expect(find.text('Aucune discussion pour le moment.'), findsOneWidget);
    },
  );
}
