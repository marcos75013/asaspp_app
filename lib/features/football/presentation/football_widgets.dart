import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

String footballDate(DateTime date) =>
    DateFormat("dd/MM/yyyy 'à' HH:mm").format(date.toLocal());

class FootballError extends StatelessWidget {
  const FootballError({super.key, required this.message, this.retry});

  final String message;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Semantics(liveRegion: true, child: Text(message)),
      if (retry != null)
        TextButton(onPressed: retry, child: const Text('Réessayer')),
    ],
  );
}
