import 'package:flutter/material.dart';

class AcademyWordmark extends StatelessWidget {
  const AcademyWordmark({super.key});

  @override
  Widget build(BuildContext context) => Text.rich(
    const TextSpan(
      text: 'DIVE ',
      children: [
        TextSpan(
          text: 'Academy',
          style: TextStyle(color: Color(0xff62e1ce)),
        ),
      ],
    ),
    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
      color: const Color(0xffe8f4f6),
      fontWeight: FontWeight.w800,
    ),
  );
}
