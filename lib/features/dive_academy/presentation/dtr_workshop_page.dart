import 'package:flutter/material.dart';
import 'academy_activity_header.dart';

import 'dtr_calculation.dart';

class DtrWorkshopPage extends StatefulWidget {
  const DtrWorkshopPage({super.key});

  @override
  State<DtrWorkshopPage> createState() => _DtrWorkshopPageState();
}

typedef _Scenario = ({
  String title,
  double depth,
  double speed,
  List<DtrStop> stops,
  int litres,
  int cylinders,
});

class _DtrWorkshopPageState extends State<DtrWorkshopPage> {
  static const _scenarios = <_Scenario>[
    (
      title: 'Remontée directe',
      depth: 18,
      speed: 9,
      stops: [],
      litres: 12,
      cylinders: 1,
    ),
    (
      title: 'Un palier fourni',
      depth: 24,
      speed: 6,
      stops: [DtrStop(6, 3)],
      litres: 12,
      cylinders: 3,
    ),
    (
      title: 'Deux paliers fournis',
      depth: 30,
      speed: 6,
      stops: [DtrStop(9, 2), DtrStop(6, 4)],
      litres: 15,
      cylinders: 2,
    ),
    (
      title: 'Durées fractionnaires',
      depth: 16,
      speed: 8,
      stops: [DtrStop(5, 2.5)],
      litres: 15,
      cylinders: 1,
    ),
  ];

  final _output = GlobalKey();
  final _briefedDtr = TextEditingController(text: '8');
  final _depth = TextEditingController();
  final _speed = TextEditingController();
  final _pressure = TextEditingController();
  final _reserve = TextEditingController();
  final _stops = <(TextEditingController, TextEditingController)>[];

  int _scenario = 0, _litres = 12, _cylinders = 1;
  DtrCalculation? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadScenario(0);
  }

  void _disposeStops() {
    for (final (depth, duration) in _stops) {
      depth.dispose();
      duration.dispose();
    }
    _stops.clear();
  }

  @override
  void dispose() {
    _briefedDtr.dispose();
    _depth.dispose();
    _speed.dispose();
    _pressure.dispose();
    _reserve.dispose();
    _disposeStops();
    super.dispose();
  }

  void _loadScenario(int index) {
    final preset = _scenarios[index];
    _scenario = index;
    _depth.text = _number(preset.depth);
    _speed.text = _number(preset.speed);
    _pressure.text = '200';
    _reserve.text = '50';
    _litres = preset.litres;
    _cylinders = preset.cylinders;
    final previousStops = List.of(_stops);
    _stops.clear();
    if (previousStops.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final (depth, duration) in previousStops) {
          depth.dispose();
          duration.dispose();
        }
      });
    }
    for (final stop in preset.stops) {
      _stops.add((
        TextEditingController(text: _number(stop.depth)),
        TextEditingController(text: _number(stop.minutes)),
      ));
    }
    _clearResult();
  }

  void _clearResult() {
    _result = null;
    _error = null;
  }

  double _value(TextEditingController field) =>
      double.tryParse(field.text.trim().replaceAll(',', '.')) ?? double.nan;

  void _calculate() {
    FocusScope.of(context).unfocus();
    setState(() {
      _clearResult();
      try {
        _result = DtrCalculation.compute(
          depth: _value(_depth),
          speed: _value(_speed),
          stops: [
            for (final (depth, minutes) in _stops)
              DtrStop(_value(depth), _value(minutes)),
          ],
          cylinderLitres: _litres,
          cylinders: _cylinders,
          startPressure: _value(_pressure),
          reservePressure: _value(_reserve),
        );
      } on FormatException catch (error) {
        _error = error.message;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final anchor = _output.currentContext;
      if (!mounted || anchor == null) return;
      Scrollable.ensureVisible(
        anchor,
        alignment: .1,
        duration: MediaQuery.disableAnimationsOf(anchor)
            ? Duration.zero
            : const Duration(milliseconds: 260),
      );
    });
  }

  static String _number(double value) =>
      (value == value.round()
              ? value.round().toString()
              : value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), ''))
          .replaceAll('.', ',');

  static String _time(double minutes) {
    final seconds = (minutes * 60).round();
    final remainder = seconds % 60;
    return remainder == 0
        ? '${seconds ~/ 60} min'
        : '${seconds ~/ 60} min $remainder s';
  }

  Widget _field(String label, String unit, TextEditingController controller) =>
      TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(_clearResult),
        decoration: InputDecoration(labelText: label, suffixText: unit),
      );

  Widget _section(String title, List<Widget> children) => Card(
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          for (final child in children) ...[const SizedBox(height: 12), child],
        ],
      ),
    ),
  );

  Widget _clubPressure() {
    final minutes = _value(_briefedDtr);
    final theme = Theme.of(context);
    return _section('Pression de décollage · règle du club', [
      const Text('Exercice avec les coefficients communiqués par ton club.'),
      TextField(
        controller: _briefedDtr,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          labelText: 'DTR annoncée au briefing',
          suffixText: 'min',
        ),
      ),
      if (minutes.isFinite &&
          minutes > 0 &&
          minutes <= DtrCalculation.maxClubDtrMinutes)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final litres in [12, 15])
              Expanded(child: _clubPressureFor(minutes, litres)),
          ],
        )
      else if (_briefedDtr.text.trim().isNotEmpty)
        Text(
          'Saisis une durée positive, jusqu’à ${DtrCalculation.maxClubDtrMinutes} min.',
          style: TextStyle(color: theme.colorScheme.error),
        ),
      const ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text('Comprendre la pression de décollage'),
        children: [
          Text(
            'Multiplie la DTR prévue par le coefficient du bloc, ajoute les 50 bar de réserve de l’exercice, puis arrondis au multiple de 10 supérieur ou égal. Les coefficients sont des hypothèses de briefing et varient selon le cadre de la plongée. En situation réelle, applique les paramètres convenus au briefing et surveille ta consommation.',
          ),
        ],
      ),
    ]);
  }

  Widget _clubPressureFor(double minutes, int litres) {
    final theme = Theme.of(context);
    final result = DtrCalculation.clubDeparturePressure(
      minutes: minutes,
      cylinderLitres: litres,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Bloc de $litres L'),
        Text(
          '${result.rounded} bar',
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          '${_number(minutes)} × ${result.rate} + 50 = ${_number(result.raw)} bar',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = _result;
    return Scaffold(
      appBar: const AcademyActivityHeader(title: 'Atelier Mission DTR'),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Construis une remontée',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Atelier théorique · Utilise des données fictives. Les paliers sont fournis, jamais calculés.',
                  ),
                  const SizedBox(height: 16),
                  _clubPressure(),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    initialValue: _scenario,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Scénario fictif',
                    ),
                    items: [
                      for (final (index, scenario) in _scenarios.indexed)
                        DropdownMenuItem(
                          value: index,
                          child: Text(scenario.title),
                        ),
                    ],
                    onChanged: (index) {
                      if (index != null) setState(() => _loadScenario(index));
                    },
                  ),
                  const SizedBox(height: 14),
                  _section('Chronologie', [
                    _field('Profondeur de départ', 'm', _depth),
                    _field('Vitesse fictive', 'm/min', _speed),
                    for (final (index, (depth, minutes)) in _stops.indexed)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text('Palier fourni ${index + 1}'),
                              ),
                              IconButton(
                                tooltip: 'Supprimer le palier ${index + 1}',
                                onPressed: () {
                                  setState(() {
                                    _stops.removeAt(index);
                                    _clearResult();
                                  });
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    depth.dispose();
                                    minutes.dispose();
                                  });
                                },
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                            ],
                          ),
                          _field(
                            'Profondeur du palier ${index + 1}',
                            'm',
                            depth,
                          ),
                          const SizedBox(height: 8),
                          _field(
                            'Durée du palier ${index + 1}',
                            'min',
                            minutes,
                          ),
                        ],
                      ),
                    OutlinedButton.icon(
                      onPressed: _stops.length >= 4
                          ? null
                          : () => setState(() {
                              _stops.add((
                                TextEditingController(),
                                TextEditingController(),
                              ));
                              _clearResult();
                            }),
                      icon: const Icon(Icons.add),
                      label: const Text('Ajouter un palier fourni'),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  _section('Stock de gaz à part', [
                    DropdownButtonFormField<int>(
                      key: ValueKey(('bloc', _scenario)),
                      initialValue: _litres,
                      decoration: const InputDecoration(
                        labelText: 'Capacité par bloc',
                      ),
                      items: [
                        for (final amount in [12, 15])
                          DropdownMenuItem(
                            value: amount,
                            child: Text('$amount L'),
                          ),
                      ],
                      onChanged: (value) => setState(() {
                        _litres = value!;
                        _clearResult();
                      }),
                    ),
                    DropdownButtonFormField<int>(
                      key: ValueKey(('nombre', _scenario)),
                      initialValue: _cylinders,
                      decoration: const InputDecoration(
                        labelText: 'Nombre de blocs identiques',
                      ),
                      items: [
                        for (final count in [1, 2, 3])
                          DropdownMenuItem(value: count, child: Text('$count')),
                      ],
                      onChanged: (value) => setState(() {
                        _cylinders = value!;
                        _clearResult();
                      }),
                    ),
                    _field('Pression initiale par bloc', 'bar', _pressure),
                    _field('Réserve par bloc', 'bar', _reserve),
                  ]),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _calculate,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 50),
                    ),
                    child: const Text('Calculer le scénario'),
                  ),
                  if (_error case final String error)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Semantics(
                        key: _output,
                        liveRegion: true,
                        child: Text(
                          error,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ),
                  if (result != null) ...[
                    const SizedBox(height: 14),
                    Semantics(
                      key: _output,
                      header: true,
                      liveRegion: true,
                      child: Text(
                        'DTR théorique · ${_time(result.totalMinutes)}',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _section('Détail de la chronologie', [
                      for (final leg in result.legs)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            leg.isStop ? Icons.timer_outlined : Icons.north,
                          ),
                          title: Text(
                            leg.isStop
                                ? 'Palier fourni à ${_number(leg.from)} m'
                                : '${_number(leg.from)} → ${_number(leg.to)} m',
                          ),
                          subtitle: Text(_time(leg.minutes)),
                        ),
                      Text(
                        'Déplacements ${_time(result.travelMinutes)} · Paliers ${_time(result.stopMinutes)}',
                      ),
                    ]),
                    const SizedBox(height: 12),
                    _section('Stock théorique au-dessus de la réserve', [
                      Text(
                        '${_number(result.availableLitres)} L ramenés à 1 bar',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Text(
                        'Cette quantité décrit le stock de départ au-dessus de la réserve. La pression finale dépend du gaz réellement consommé.',
                      ),
                    ]),
                  ],
                  const SizedBox(height: 10),
                  const ExpansionTile(
                    leading: Icon(Icons.lightbulb_outline),
                    title: Text('Comprendre les deux calculs'),
                    childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                    children: [
                      Text(
                        'Pour la chronologie, divise la distance de chaque déplacement par la vitesse fournie puis ajoute les durées des paliers donnés.',
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Pour le stock, multiplie la capacité totale des blocs par l’écart entre pression initiale et réserve, rapporté à 1 bar. Les deux résultats répondent à des questions différentes.',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
