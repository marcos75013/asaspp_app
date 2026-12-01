import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/widgets/pulse_page_header.dart';
import '../data/models/mobile_auth_api_service.dart';

class PasswordResetPage extends StatefulWidget {
  const PasswordResetPage({super.key, this.initialEmail = '', this.token});

  final String initialEmail;
  final String? token;

  @override
  State<PasswordResetPage> createState() => _PasswordResetPageState();
}

class _PasswordResetPageState extends State<PasswordResetPage> {
  final _form = GlobalKey<FormState>();
  final _auth = MobileAuthApiService(ApiClient(AuthStorage()));
  late final _email = TextEditingController(text: widget.initialEmail);
  final _password = TextEditingController();
  bool _sending = false;
  bool _sent = false;
  bool _expired = false;
  String? _error;

  bool get _fromEmail => widget.token != null;
  bool get _invalidLink =>
      _expired || !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(widget.token ?? '');

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _backToLogin() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/login');
    }
  }

  Future<void> _submit() async {
    if (_sending || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      if (_fromEmail) {
        await _auth.resetPassword(widget.token!, _password.text);
      } else {
        await _auth.requestPasswordReset(_email.text.trim());
      }
      if (!mounted) return;
      if (_fromEmail) {
        final messenger = ScaffoldMessenger.of(context);
        context.replace('/login');
        messenger.showSnackBar(
          const SnackBar(content: Text('Ton mot de passe a été modifié.')),
        );
      } else {
        setState(() => _sent = true);
      }
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _expired = _fromEmail && error.response?.statusCode == 401;
        if (!_expired) {
          _error = 'Impossible de continuer. Réessaie dans un instant.';
        }
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _fromEmail ? 'Nouveau mot de passe' : 'Mot de passe oublié';
    return Theme(
      data: PulseTheme.build(Theme.of(context).brightness),
      child: Scaffold(
        appBar: PulsePageHeader(title: title, backEnabled: !_sending),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_sent) ...[
                            const Text(
                              'Si un compte actif est associé à cette adresse, tu vas recevoir un lien pour réinitialiser ton mot de passe. Pense à vérifier les courriers indésirables.',
                            ),
                          ] else if (_fromEmail && _invalidLink) ...[
                            const Text(
                              'Ce lien est invalide, a expiré ou a déjà été utilisé.',
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: () =>
                                  context.replace('/forgot-password'),
                              child: const Text('Demander un nouveau lien'),
                            ),
                          ] else ...[
                            if (_fromEmail) ...[
                              const Text(
                                'Choisis un mot de passe d’au moins 8 caractères.',
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _password,
                                obscureText: true,
                                autofillHints: const [
                                  AutofillHints.newPassword,
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Nouveau mot de passe',
                                ),
                                validator: (value) {
                                  if ((value ?? '').trim().length < 8) {
                                    return 'Saisis au moins 8 caractères.';
                                  }
                                  if (utf8.encode(value!).length > 72) {
                                    return 'Ce mot de passe est trop long.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                obscureText: true,
                                autofillHints: const [
                                  AutofillHints.newPassword,
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Confirmer le mot de passe',
                                ),
                                validator: (value) => value != _password.text
                                    ? 'Les mots de passe doivent être identiques.'
                                    : null,
                              ),
                            ] else ...[
                              const Text(
                                'Saisis l’adresse e-mail utilisée pour te connecter à MultiAsso.',
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                autofillHints: const [AutofillHints.email],
                                decoration: const InputDecoration(
                                  labelText: 'Adresse e-mail',
                                ),
                                validator: (value) =>
                                    RegExp(
                                      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                    ).hasMatch(value?.trim() ?? '')
                                    ? null
                                    : 'Saisis une adresse e-mail valide.',
                              ),
                            ],
                            if (_error case final error?) ...[
                              const SizedBox(height: 12),
                              Text(
                                error,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            FilledButton(
                              onPressed: _sending ? null : _submit,
                              child: Text(
                                _sending
                                    ? 'Envoi en cours…'
                                    : _fromEmail
                                    ? 'Changer mon mot de passe'
                                    : 'Envoyer le lien',
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _sending ? null : _backToLogin,
                            child: const Text('Retour à la connexion'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
