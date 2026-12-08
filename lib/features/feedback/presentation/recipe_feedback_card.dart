import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/pulse_theme.dart';

const _feedbackPath = '/api/mobile/feedback';

class RecipeFeedbackCard extends StatefulWidget {
  const RecipeFeedbackCard({super.key, required this.client});

  final ApiClient client;

  @override
  State<RecipeFeedbackCard> createState() => _RecipeFeedbackCardState();
}

class _RecipeFeedbackCardState extends State<RecipeFeedbackCard> {
  late final Future<bool> _enabled = _loadAvailability();

  Future<bool> _loadAvailability() async {
    final response = await widget.client.dio.get<Map<String, dynamic>>(
      _feedbackPath,
    );
    return response.data?['enabled'] == true;
  }

  Future<void> _open() async {
    final sent = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _FeedbackDialog(client: widget.client),
    );
    if (!mounted || sent != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Merci, ton retour a été envoyé.')),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _enabled,
    builder: (context, snapshot) {
      if (snapshot.data != true) return const SizedBox.shrink();
      final theme = Theme.of(context);
      final palette = PulseAccent.purple.colors(theme.brightness);
      return Card(
        margin: EdgeInsets.zero,
        shape: PulseTheme.referenceCardShape(theme.brightness),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 5,
          ),
          leading: Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.feedback_outlined, color: palette.foreground),
          ),
          title: const Text('Donner ton avis'),
          subtitle: const Text('Signaler un bug ou proposer une amélioration'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _open,
        ),
      );
    },
  );
}

enum _FeedbackKind {
  bug('BUG', 'Signaler un bug'),
  idea('IDEA', 'Proposer une amélioration');

  const _FeedbackKind(this.code, this.label);
  final String code;
  final String label;
}

class _FeedbackDialog extends StatefulWidget {
  const _FeedbackDialog({required this.client});

  final ApiClient client;

  @override
  State<_FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<_FeedbackDialog> {
  final _form = GlobalKey<FormState>();
  final _message = TextEditingController();
  _FeedbackKind _kind = _FeedbackKind.bug;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending || !_form.currentState!.validate()) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.client.dio.post<void>(
        _feedbackPath,
        data: {'kind': _kind.code, 'message': _message.text.trim()},
      );
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = switch (error.response?.statusCode) {
          404 => 'La période de recette est terminée.',
          429 => 'Patiente un moment avant d’envoyer un autre retour.',
          _ => 'Ton retour n’a pas pu être envoyé. Réessaie.',
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_sending,
    child: AlertDialog(
      title: const Text('Donner ton avis'),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<_FeedbackKind>(
              initialValue: _kind,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Type de retour'),
              items: [
                for (final kind in _FeedbackKind.values)
                  DropdownMenuItem(value: kind, child: Text(kind.label)),
              ],
              onChanged: _sending
                  ? null
                  : (kind) {
                      if (kind != null) setState(() => _kind = kind);
                    },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _message,
              readOnly: _sending,
              minLines: 3,
              maxLines: 5,
              maxLength: 2000,
              decoration: InputDecoration(
                labelText: 'Ton message',
                hintText: _kind == _FeedbackKind.bug
                    ? 'Sur quel écran et que s’est-il passé ?'
                    : 'Qu’aimerais-tu améliorer ?',
              ),
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'Écris un message avant de l’envoyer.'
                  : null,
            ),
            const Text(
              'Ton message sera envoyé par e-mail à l’équipe MultiAsso.',
            ),
            if (_error case final error?)
              Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _sending ? null : _send,
          child: Text(_sending ? 'Envoi…' : 'Envoyer'),
        ),
      ],
    ),
  );
}
