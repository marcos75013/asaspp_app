import 'package:flutter/material.dart';
import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';
import 'academy_game_frame.dart';

class IncidentPage extends StatefulWidget {
  const IncidentPage({
    super.key,
    required this.clubId,
    this.api,
    this.exerciseId,
  });
  final int clubId;
  final String? exerciseId;
  final AcademyGameApi? api;
  @override
  State<IncidentPage> createState() => _IncidentPageState();
}

class _IncidentPageState extends State<IncidentPage> {
  static const game = 'detective-des-incidents';
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  final scroll = ScrollController();
  List<Json> files = [];
  List<String> path = [];
  List<Json> decisions = [];
  Json? file;
  Json? scene;
  String? selected;
  int version = 0;
  bool busy = true;
  bool failed = false;
  bool changedClub = false;

  @override
  void initState() {
    super.initState();
    AuthStorage.associationChanges.addListener(_clubChanged);
    _load();
  }

  void _clubChanged() => setState(() => changedClub = true);

  @override
  void dispose() {
    AuthStorage.associationChanges.removeListener(_clubChanged);
    scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final board = await api.exerciseBoard(game);
      if (!mounted || changedClub) return;
      if (board['schemaVersion'] != 1) throw const FormatException();
      final cases = exerciseItems(board, 'scenarios', widget.exerciseId);
      if (cases.isEmpty) throw const FormatException();
      version = board['contentVersion'];
      files = cases;
      if (widget.exerciseId != null) _open(cases.single);
    } catch (_) {
      if (mounted) failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _open(Json? dossier) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      file = dossier;
      scene = dossier?['opening'];
      path = [];
      decisions = [];
      selected = null;
      failed = false;
    });
  }

  Future<void> _choose() async {
    if (selected == null || busy || changedClub) return;
    final nextPath = [...path, selected!];
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await api.checkExercise(game, version, {
        'scenarioId': file!['id'],
        'path': nextPath,
      });
      if (!mounted || changedClub) return;
      final history = List<Json>.from(result['decisions']);
      final Json? next = result['scene'];
      if (history.length != nextPath.length) throw const FormatException();
      if (scroll.hasClients) scroll.jumpTo(0);
      setState(() {
        path = nextPath;
        decisions = history;
        scene = next;
        selected = null;
      });
    } catch (_) {
      if (mounted) failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _feedback(Json entry) {
    final prudent = entry['prudent'] == true;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(
          prudent ? Icons.check_circle_outline : Icons.lightbulb_outline,
          semanticLabel: prudent ? 'Décision prudente' : 'À revoir',
        ),
        title: Text(entry['choice']),
        subtitle: Text(entry['explanation']),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AcademyGameFrame(
    title: "Détective des incidents",
    builder: (context) => _content(Theme.of(context)),
  );

  Widget _content(ThemeData theme) => changedClub
      ? const Text('Le club actif a changé. Reviens à ton accueil.')
      : files.isEmpty
      ? (busy
            ? const CircularProgressIndicator(
                semanticsLabel: 'Chargement des dossiers',
              )
            : TextButton(
                onPressed: _load,
                child: const Text('Jeu indisponible · Réessayer'),
              ))
      : ListView(
          controller: scroll,
          padding: PulseTheme.pagePadding,
          children: [
            if (file == null) ...[
              const AcademyGameIntro(
                title: 'Carnet d’enquête',
                level: 'N2–N4',
                description:
                    'Choisis un dossier fictif. Tes décisions déterminent les indices que tu découvriras.',
              ),
              const SizedBox(height: 12),
              for (final (i, dossier) in files.indexed)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(child: Text('${i + 1}')),
                    title: Text(dossier['title']),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(dossier),
                  ),
                ),
            ] else ...[
              AcademyGameIntro(
                title: file!['title'],
                level: 'N2–N4',
                description: scene == null
                    ? 'Relis les faits et les conséquences de tes décisions.'
                    : 'Observe les indices avant de choisir.',
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: path.length / 2,
                semanticsLabel: 'Décisions prises',
              ),
              const SizedBox(height: 16),
              if (scene != null) ...[
                if (decisions.isNotEmpty) _feedback(decisions.last),
                AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  child: _EvidenceCard(
                    key: ValueKey((file!['id'], path.length)),
                    step: path.length + 1,
                    clue: scene!['clue'],
                  ),
                ),
                const SizedBox(height: 12),
                RadioGroup<String>(
                  groupValue: selected,
                  onChanged: (value) {
                    if (!busy) setState(() => selected = value);
                  },
                  child: Column(
                    children: [
                      for (final option in List<Json>.from(scene!['options']))
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          color: selected == option['id']
                              ? theme.colorScheme.primaryContainer
                              : null,
                          child: RadioListTile<String>(
                            value: option['id'],
                            title: Text(option['label']),
                            enabled: !busy,
                          ),
                        ),
                    ],
                  ),
                ),
                if (failed)
                  const Text(
                    'Vérification indisponible. Ta décision est conservée.',
                  ),
                FilledButton(
                  onPressed: busy || selected == null ? null : _choose,
                  child: Text(
                    busy ? 'Vérification…' : 'Choisir cette décision',
                  ),
                ),
              ] else ...[
                Semantics(
                  liveRegion: true,
                  header: true,
                  child: Text(
                    'Débrief de l’enquête',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.fact_check_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${decisions.where((entry) => entry['prudent'] == true).length} / ${decisions.length} décisions prudentes',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                for (final entry in decisions) _feedback(entry),
                const SizedBox(height: 4),
                FilledButton.icon(
                  onPressed: () => _open(file),
                  icon: const Icon(Icons.replay),
                  label: const Text('Explorer une autre branche'),
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: busy ? null : () => _open(null),
                child: const Text('Tous les dossiers'),
              ),
            ],
            const SizedBox(height: 12),
            const AcademyGameLesson(
              title: 'Construire un débrief à partir des faits',
              paragraphs: [
                "Distingue ce qu’une personne a observé, ce qu’elle a entendu et ce qu’elle suppose. Note la source et le moment si tu les connais.",
                "Une donnée inconnue peut rester inconnue. Rejoue l’autre branche du dossier pour comparer les informations révélées par tes choix.",
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Recette pédagogique · N2–N4. Situations fictives en cours de validation pédagogique.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        );
}

class _EvidenceCard extends StatelessWidget {
  const _EvidenceCard({super.key, required this.step, required this.clue});
  final int step;
  final String clue;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xff102f45), Color(0xff12505a)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(
              child: CustomPaint(size: Size(180, 64), painter: _DiveSketch()),
            ),
            Row(
              children: [
                const Icon(
                  Icons.find_in_page_outlined,
                  color: Color(0xff69e2cf),
                ),
                const SizedBox(width: 8),
                Text(
                  'Indice $step sur 2',
                  style: const TextStyle(
                    color: Color(0xffa4f5e4),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                clue,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// A small field-notes illustration, independent of the case evidence.
class _DiveSketch extends CustomPainter {
  const _DiveSketch();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 180, size.height / 64);
    final ink = Paint()
      ..color = const Color(0xff79dace)
      ..strokeCap = StrokeCap.round;
    final suit = Paint()
      ..color = const Color(0xff5988aa)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7;
    canvas.drawLine(const Offset(85, 38), const Offset(66, 49), suit);
    canvas.drawLine(const Offset(66, 49), const Offset(48, 41), suit);
    canvas.drawLine(const Offset(84, 34), const Offset(63, 34), suit);
    canvas.drawLine(const Offset(63, 34), const Offset(43, 26), suit);
    ink.strokeWidth = 5;
    canvas.drawLine(const Offset(48, 41), const Offset(31, 40), ink);
    canvas.drawLine(const Offset(43, 26), const Offset(27, 21), ink);
    canvas.drawOval(const Rect.fromLTWH(79, 25, 36, 20), suit);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(78, 17, 33, 10),
        const Radius.circular(5),
      ),
      ink,
    );
    canvas.drawCircle(
      const Offset(119, 26),
      9,
      Paint()..color = const Color(0xffe6bca2),
    );
    canvas.drawLine(
      const Offset(119, 24),
      const Offset(128, 24),
      suit..strokeWidth = 5,
    );
    canvas.drawLine(const Offset(104, 39), const Offset(119, 44), suit);
    canvas.drawLine(const Offset(119, 44), const Offset(129, 36), suit);
    ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(const Offset(137, 23), 2, ink);
    canvas.drawCircle(const Offset(142, 14), 3.5, ink);
    canvas.drawCircle(const Offset(152, 6), 4, ink);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DiveSketch oldDelegate) => false;
}
