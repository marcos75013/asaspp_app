import 'dart:math';
import 'package:flutter/material.dart';
import 'marine_figure.dart';

/// Six pairs per round, with explicit mismatch dismissal and no timed response.
class MarineMemory extends StatefulWidget {
  const MarineMemory({super.key, required this.figures});
  final List<String> figures;
  @override
  State<MarineMemory> createState() => _MarineMemoryState();
}

class _MarineMemoryState extends State<MarineMemory> {
  final matched = <int>{};
  final visible = <int>[];
  List<String> deck = [];
  int series = 0;
  int tries = 0;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    final pool = List.generate(
      min(6, widget.figures.length),
      (i) => widget.figures[(series * 6 + i) % widget.figures.length],
    );
    deck = [...pool, ...pool]..shuffle(Random());
    matched.clear();
    visible.clear();
    tries = 0;
  }

  void _reveal(int i) {
    if (matched.contains(i) || visible.contains(i) || visible.length == 2) {
      return;
    }
    setState(() {
      visible.add(i);
      if (visible.length == 2) {
        tries++;
        if (deck[visible.first] == deck[visible.last]) {
          matched.addAll(visible);
          visible.clear();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        '${matched.length ~/ 2} / ${deck.length ~/ 2} paires · $tries essais',
      ),
      const Text(
        'Retrouve les deux dessins identiques. Les cartes restent visibles après une erreur jusqu’à ce que tu les masques.',
      ),
      const SizedBox(height: 12),
      if (deck.isEmpty) const Text('Aucune carte disponible.'),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: deck.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 16 / 10,
        ),
        itemBuilder: (_, i) {
          final revealed = matched.contains(i) || visible.contains(i);
          return Semantics(
            key: ValueKey('marine-card-$i'),
            label:
                'Carte ${i + 1}${matched.contains(i) ? ', paire trouvée' : ''}',
            child: Card(
              child: InkWell(
                onTap: () => _reveal(i),
                child: revealed
                    ? MarineFigure(
                        figure: deck[i],
                        description: 'Dessin de la carte ${i + 1}',
                      )
                    : const Center(child: Icon(Icons.waves, size: 40)),
              ),
            ),
          );
        },
      ),
      if (visible.length == 2)
        TextButton(
          onPressed: () => setState(visible.clear),
          child: const Text('Masquer ces deux cartes'),
        ),
      if (matched.length == deck.length && deck.isNotEmpty)
        Semantics(
          liveRegion: true,
          child: Text('Toutes les paires sont retrouvées !'),
        ),
      TextButton(
        onPressed: () => setState(() {
          series++;
          _reset();
        }),
        child: const Text('Nouvelle série'),
      ),
    ],
  );
}
