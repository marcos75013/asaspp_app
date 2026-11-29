import 'package:flutter/material.dart';
import '../../../../core/widgets/member_avatar.dart';
import '../../data/admin_api.dart';
import 'admin_page_frame.dart';

class AdminTextResourcesPage extends StatefulWidget {
  final bool payments;
  final AdminApi? api;
  const AdminTextResourcesPage({super.key, required this.payments, this.api});
  @override
  State<AdminTextResourcesPage> createState() => _AdminTextResourcesPageState();
}

class _AdminTextResourcesPageState extends State<AdminTextResourcesPage> {
  late final AdminApi api = widget.api ?? AdminApi();
  final title = TextEditingController();
  final content = TextEditingController();
  List<Map<String, dynamic>> signatories = [];
  int? selectedSignatory;
  bool signatoryChanged = false;
  int formRevision = 0;
  String? previousSignature;
  final key = GlobalKey<FormState>();
  List<Map<String, dynamic>> items = [];
  bool loading = true, saving = false, published = true;
  String? error;
  int? editing;
  String get path => widget.payments
      ? '/api/payment-links'
      : '/api/admin-association/messages';
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    title.dispose();
    content.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final results = await Future.wait([
        api.list(path),
        if (!widget.payments) api.list('$path/signatories'),
      ]);
      if (mounted) {
        setState(() {
          items = results.first;
          if (!widget.payments) signatories = results.last;
        });
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Impossible de charger les données.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void clear() {
    title.clear();
    content.clear();
    selectedSignatory = null;
    signatoryChanged = false;
    previousSignature = null;
    setState(() {
      formRevision++;
      editing = null;
      published = true;
    });
  }

  Future<void> save() async {
    if (!key.currentState!.validate() || saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    final data = widget.payments
        ? {
            'title': title.text.trim(),
            'url': content.text.trim(),
            'published': published,
          }
        : {
            'title': title.text.trim(),
            'content': content.text.trim(),
            if (signatoryChanged) 'signatureMembershipId': selectedSignatory,
            'published': published,
          };
    try {
      await api.save(path, data, id: editing);
      if (!mounted) return;
      clear();
      await load();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Enregistré.')));
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Enregistrement impossible. Vérifiez vos droits et réessayez.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> remove(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ?'),
        content: Text('Supprimer « ${item['title']} » ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await api.delete(path, item['id'] as int);
      await load();
    } catch (_) {
      if (mounted) setState(() => error = 'Suppression impossible.');
    }
  }

  @override
  Widget build(BuildContext context) => AdminPageFrame(
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        AdminFormTitle(
          widget.payments ? 'Liens de' : 'Messages du',
          widget.payments ? 'paiement' : 'club',
        ),
        if (error != null) ...[
          AdminFormError(error!),
          if (items.isEmpty)
            TextButton(onPressed: load, child: const Text('Recharger')),
        ],
        Form(
          key: key,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                editing == null
                    ? (widget.payments ? 'Ajouter un lien' : 'Nouveau message')
                    : (widget.payments
                          ? 'Modifier le lien'
                          : 'Modifier le message'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Titre'),
                maxLength: 150,
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Le titre est obligatoire.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: content,
                decoration: InputDecoration(
                  labelText: widget.payments ? 'Lien de paiement' : 'Message',
                ),
                maxLines: widget.payments ? 1 : 5,
                validator: (v) {
                  final s = v?.trim() ?? '';
                  if (s.isEmpty) return 'Ce champ est obligatoire.';
                  if (widget.payments) {
                    final u = Uri.tryParse(s);
                    if (u == null ||
                        !['http', 'https'].contains(u.scheme.toLowerCase()) ||
                        u.host.isEmpty ||
                        u.userInfo.isNotEmpty) {
                      return 'Saisissez un lien HTTP ou HTTPS valide.';
                    }
                  }
                  return null;
                },
              ),
              if (!widget.payments) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  key: ValueKey((editing, formRevision)),
                  initialValue:
                      selectedSignatory ?? (signatoryChanged ? 0 : null),
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Signataire (facultatif)',
                  ),
                  hint: Text(
                    (!signatoryChanged ? previousSignature : null) ??
                        'Choisir un administrateur ou un moniteur',
                    overflow: TextOverflow.ellipsis,
                  ),
                  items: [
                    const DropdownMenuItem<int>(
                      value: 0,
                      child: Text('Sans signature'),
                    ),
                    for (final member in signatories)
                      DropdownMenuItem<int>(
                        value: member['membershipId'] as int,
                        child: Row(
                          children: [
                            MemberAvatar(
                              name: member['name'] as String,
                              url: member['avatarUrl'] as String?,
                              radius: 15,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                member['name'] as String,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  onChanged: saving
                      ? null
                      : (value) => setState(() {
                          selectedSignatory = value == 0 ? null : value;
                          signatoryChanged = true;
                        }),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Visible par les membres'),
                value: published,
                onChanged: (v) => setState(() => published = v),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  FilledButton(
                    onPressed: saving ? null : save,
                    child: Text(saving ? 'Enregistrement…' : 'Enregistrer'),
                  ),
                  if (editing != null)
                    TextButton(onPressed: clear, child: const Text('Annuler')),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          widget.payments ? 'Liens de paiement' : 'Messages',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (loading)
          const Center(child: CircularProgressIndicator())
        else if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Aucun élément pour le moment.'),
          )
        else
          ...items.map(
            (item) => Card(
              child: ListTile(
                leading: Icon(
                  widget.payments ? Icons.credit_card : Icons.campaign_outlined,
                ),
                title: Text(item['title'] as String? ?? ''),
                subtitle: Text(
                  item['published'] == true ? 'Publié' : 'Brouillon',
                ),
                onTap: () {
                  title.text = item['title'] as String? ?? '';
                  content.text =
                      item[widget.payments ? 'url' : 'content'] as String? ??
                      '';
                  previousSignature = item['signature'] as String?;
                  signatoryChanged = false;
                  if (previousSignature?.trim().isEmpty == true) {
                    previousSignature = null;
                  }
                  final id = item['signatureMembershipId'];
                  selectedSignatory =
                      signatories.any((m) => m['membershipId'] == id)
                      ? id as int
                      : null;
                  setState(() {
                    editing = item['id'] as int;
                    published = item['published'] == true;
                  });
                },
                trailing: IconButton(
                  tooltip: 'Supprimer',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => remove(item),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
