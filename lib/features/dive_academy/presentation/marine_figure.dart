import 'package:flutter/material.dart';

class MarineFigure extends StatelessWidget {
  const MarineFigure({
    super.key,
    required this.figure,
    required this.description,
  });

  final String figure;
  final String description;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: AspectRatio(
      aspectRatio: 16 / 9,
      child: Image.asset(
        'assets/dive_academy/marine/$figure.webp',
        semanticLabel: description,
        fit: BoxFit.cover,
        errorBuilder: (context, _, _) => ColoredBox(
          color: Theme.of(context).colorScheme.surface,
          child: Center(
            child: Icon(
              Icons.image_not_supported_outlined,
              semanticLabel: description,
            ),
          ),
        ),
      ),
    ),
  );
}
