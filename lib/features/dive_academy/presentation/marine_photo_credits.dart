import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> showMarinePhotoCredits(BuildContext context) {
  final credits = DefaultAssetBundle.of(context)
      .loadString('assets/dive_academy/marine/credits.json')
      .then((text) => (jsonDecode(text) as List).cast<Map<String, dynamic>>());

  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Crédits photographiques'),
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: credits,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text(
                'Les crédits sont momentanément indisponibles.',
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, photo) in snapshot.data!.indexed) ...[
                  if (index > 0) const Divider(),
                  Text(
                    "${photo['species_fr']} · ${photo['species_scientific']}",
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text("${photo['photographer']} · ${photo['license']}"),
                  Text(photo['file_title'] as String),
                  Text(photo['modifications'] as String),
                  Wrap(
                    children: [
                      TextButton(
                        onPressed: () =>
                            _open(context, photo['source_url'] as String),
                        child: const Text('Fiche d’origine'),
                      ),
                      TextButton(
                        onPressed: () =>
                            _open(context, photo['license_url'] as String),
                        child: const Text('Licence'),
                      ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
      ],
    ),
  );
}

Future<void> _open(BuildContext context, String url) async {
  try {
    if (await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
      return;
    }
  } on PlatformException {
    // Le navigateur externe peut être indisponible sur cet appareil.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Impossible d’ouvrir ce lien.')),
    );
  }
}
