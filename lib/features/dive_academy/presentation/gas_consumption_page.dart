import 'package:flutter/material.dart';
import '../../../core/storage/auth_storage.dart';
import '../../../core/theme/pulse_theme.dart';
import '../data/academy_game_api.dart';

class GasConsumptionPage extends StatefulWidget {
  const GasConsumptionPage({
    super.key,
    required this.clubId,
    this.api,
    this.exerciseId,
  });
  final int clubId;
  final String? exerciseId;
  final AcademyGameApi? api;

  @override
  State<GasConsumptionPage> createState() => _GasConsumptionPageState();
}

class _GasConsumptionPageState extends State<GasConsumptionPage> {
  late final api = widget.api ?? AcademyGameApi(widget.clubId, AuthStorage());
  final input = TextEditingController();
  final scroll = ScrollController();
  final feedback = <Json>[];
  static final number = RegExp(r'^[0-9]{1,6}([.,][0-9]{1,2})?$');
  List<Json> questions = [];
  int version = 0;
  int index = 0;
  bool busy = true;
  bool changedClub = false;
  String? error;
  bool get checked => feedback.length > index;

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
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final board = await api.gasBoard();
      if (!mounted) return;
      questions = exerciseItems(board, 'questions', widget.exerciseId);
      version = board['contentVersion'];
    } catch (_) {
      error = 'Les exercices sont indisponibles.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _check() async {
    if (busy || checked || changedClub) return;
    if (!number.hasMatch(input.text.trim())) {
      setState(
        () => error =
            'Saisis un nombre positif ou nul avec deux décimales au maximum.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await api.checkGas(
        version,
        questions[index]['id'],
        input.text.trim(),
      );
      if (mounted && !changedClub) feedback.add(result);
    } catch (_) {
      error = 'Vérification indisponible. Tu peux réessayer avec ta réponse.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _advance({bool restart = false}) {
    FocusScope.of(context).unfocus();
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      if (restart) feedback.clear();
      index = restart ? 0 : index + 1;
      input.clear();
      error = null;
    });
  }

  void _key(String key) {
    final value = input.value;
    var start = value.selection.isValid
        ? value.selection.start
        : value.text.length;
    final end = value.selection.isValid
        ? value.selection.end
        : value.text.length;
    final insert = key == '⌫' ? '' : key;
    if (key == '⌫' && start == end && start > 0) start--;
    final text = value.text.replaceRange(start, end, insert);
    input.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: start + insert.length),
    );
    setState(() => error = null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(title: const Text('Gestion des gaz')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: changedClub
                  ? const Text('Le club actif a changé. Reviens à ton accueil.')
                  : questions.isEmpty
                  ? (busy
                        ? const CircularProgressIndicator(
                            semanticsLabel: 'Chargement des exercices',
                          )
                        : TextButton(
                            onPressed: _load,
                            child: const Text('Jeu indisponible · Réessayer'),
                          ))
                  : ListView(
                      controller: scroll,
                      padding: PulseTheme.pagePadding,
                      children: [
                        Text(
                          'DÉMO LOCALE · N2–N3',
                          style: TextStyle(
                            color: PulseAccent.teal
                                .colors(theme.brightness)
                                .foreground,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        LinearProgressIndicator(
                          value: feedback.length / questions.length,
                          semanticsLabel: 'Calculs vérifiés',
                        ),
                        const SizedBox(height: 16),
                        if (index == questions.length) ...[
                          Text(
                            'Ton bilan',
                            style: theme.textTheme.headlineMedium,
                          ),
                          Text(
                            '${feedback.where((f) => f['correct'] == true).length} / ${questions.length} calculs justes',
                          ),
                          for (var i = 0; i < feedback.length; i++)
                            ListTile(
                              leading: Icon(
                                feedback[i]['correct']
                                    ? Icons.check_circle_outline
                                    : Icons.info_outline,
                                semanticLabel: feedback[i]['correct']
                                    ? 'Juste'
                                    : 'À revoir',
                              ),
                              title: Text(questions[i]['title']),
                              subtitle: Text(
                                '${feedback[i]['expected']} ${feedback[i]['unit']}',
                              ),
                            ),
                          FilledButton(
                            onPressed: () => _advance(restart: true),
                            child: const Text('Rejouer'),
                          ),
                        ] else
                          ..._exercise(theme),
                        const SizedBox(height: 16),
                        Text(
                          'Données fictives · Gaz idéal, température constante, surface à 1 bar. Exercice théorique en attente de validation pédagogique.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _exercise(ThemeData theme) {
    final question = questions[index];
    final accent = PulseAccent.teal.colors(theme.brightness);
    return [
      Text('Calcul ${index + 1} sur ${questions.length}'),
      const SizedBox(height: 4),
      Semantics(
        header: true,
        child: Text(question['title'], style: theme.textTheme.headlineMedium),
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (_, constraints) {
          final width = constraints.maxWidth < 260
              ? constraints.maxWidth
              : (constraints.maxWidth - 8) / 2;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final datum in List<Json>.from(question['readings']))
                SizedBox(
                  width: width,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: accent.background,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            datum['label'],
                            style: theme.textTheme.labelLarge,
                          ),
                          Text(
                            datum['value'],
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: accent.foreground,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 16),
      Text(question['prompt'], style: theme.textTheme.titleMedium),
      const SizedBox(height: 12),
      TextField(
        controller: input,
        readOnly: checked || busy,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() => error = null),
        onSubmitted: (_) => _check(),
        decoration: InputDecoration(
          labelText: 'Ta réponse en ${question['unit']}',
          suffixText: question['unit'],
          border: const OutlineInputBorder(),
        ),
      ),
      if (error != null)
        Semantics(
          liveRegion: true,
          child: Text(error!, style: TextStyle(color: theme.colorScheme.error)),
        ),
      const SizedBox(height: 8),
      if (!checked && MediaQuery.viewInsetsOf(context).bottom == 0)
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          [',', '0', '⌫'],
        ])
          Row(
            children: [
              for (final key in row)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: OutlinedButton(
                      onPressed: busy ? null : () => _key(key),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                      ),
                      child: key == '⌫'
                          ? const Icon(
                              Icons.backspace_outlined,
                              semanticLabel: 'Effacer un chiffre',
                            )
                          : Text(key),
                    ),
                  ),
                ),
            ],
          ),
      if (checked) ...[
        Semantics(
          liveRegion: true,
          child: Card(
            child: ListTile(
              leading: Icon(
                feedback.last['correct']
                    ? Icons.check_circle_outline
                    : Icons.lightbulb_outline,
              ),
              title: Text(
                feedback.last['correct']
                    ? 'Calcul juste'
                    : 'À revoir · ${feedback.last['expected']} ${feedback.last['unit']}',
              ),
              subtitle: Text(feedback.last['explanation']),
            ),
          ),
        ),
        FilledButton(
          onPressed: _advance,
          child: Text(
            index + 1 == questions.length ? 'Voir mon bilan' : 'Calcul suivant',
          ),
        ),
      ] else
        FilledButton(
          onPressed: busy ? null : _check,
          child: Text(busy ? 'Vérification…' : 'Vérifier le calcul'),
        ),
    ];
  }
}
