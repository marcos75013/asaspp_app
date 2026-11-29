import '../../../core/theme/pulse_theme.dart';
import '../../../core/widgets/pulse_gradient_heading.dart';
import '../../../core/widgets/pulse_page_header.dart';
import '../../context/cubit/context_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/auth_storage.dart';
import '../data/models/association_document_model.dart';
import '../data/services/documents_repository.dart';
import '../data/services/mobile_documents_api_service.dart';

class DocumentsLibraryPage extends StatefulWidget {
  final DocumentsRepository? repository;

  const DocumentsLibraryPage({super.key, this.repository});

  @override
  State<DocumentsLibraryPage> createState() => _DocumentsLibraryPageState();
}

class _DocumentsLibraryPageState extends State<DocumentsLibraryPage> {
  int? selectedCategoryId;
  String search = "";
  List<AssociationDocumentModel> documents = const [];
  List<DocumentCategoryModel> categories = const [];
  bool loading = true;
  String? errorMessage;

  late final DocumentsRepository _repository =
      widget.repository ?? MobileDocumentsApiService(ApiClient(AuthStorage()));

  @override
  void initState() {
    super.initState();
    loadDocuments();
  }

  Future<void> loadDocuments() async {
    setState(() {
      loading = true;
      errorMessage = null;
    });
    try {
      final values = await Future.wait([
        _repository.getPublishedDocuments(),
        _repository.getCategories(),
      ]);
      if (!mounted) return;
      setState(() {
        documents = values[0] as List<AssociationDocumentModel>;
        categories = values[1] as List<DocumentCategoryModel>;
      });
    } catch (_) {
      if (mounted) setState(() => errorMessage = 'Chargement impossible.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> openDocument(AssociationDocumentModel document) async {
    try {
      if (document.isLink) {
        final uri = Uri.tryParse(document.externalUrl!.trim());
        if (uri == null ||
            !['http', 'https'].contains(uri.scheme.toLowerCase()) ||
            uri.host.isEmpty ||
            uri.userInfo.isNotEmpty) {
          throw StateError('Lien invalide');
        }
        if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          throw StateError('Aucune application disponible');
        }
      } else {
        await _repository.openFile(document);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’ouvrir ce document.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredDocs = documents.where((doc) {
      final matchesCategory =
          selectedCategoryId == null || doc.categoryId == selectedCategoryId;

      final query = search.toLowerCase();
      final matchesSearch =
          doc.title.toLowerCase().contains(query) ||
          doc.originalFilename.toLowerCase().contains(query);

      return matchesCategory && matchesSearch;
    }).toList();

    final theme = PulseTheme.build(Theme.of(context).brightness);
    final colors = theme.colorScheme;
    final accents = PulseTheme.headingGradient(theme.brightness).colors;
    final club = context
        .watch<ContextCubit?>()
        ?.state
        .context
        ?.currentAssociation;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: PulsePageHeader(
          title: 'Bibliothèque',
          associationName: club?.associationName,
          logoUrl: club?.logoUrl,
        ),
        body: SafeArea(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topRight,
                radius: 1,
                colors: [
                  Color.alphaBlend(
                    accents.last.withValues(alpha: .09),
                    theme.scaffoldBackgroundColor,
                  ),
                  theme.scaffoldBackgroundColor,
                ],
              ),
            ),
            child: RefreshIndicator(
              onRefresh: loadDocuments,
              child: ListView.builder(
                padding: PulseTheme.pagePadding,
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount:
                    1 +
                    (loading || errorMessage != null || filteredDocs.isEmpty
                        ? 1
                        : filteredDocs.length),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'RESSOURCES DU CLUB',
                          style: theme.textTheme.labelSmall?.copyWith(
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w800,
                            color: accents.last,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const PulseGradientHeading(
                          prefix: 'Ta',
                          accent: 'bibliothèque',
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Tout ce qu’il faut savoir, à portée de main.',
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          onChanged: (value) => setState(() => search = value),
                          decoration: InputDecoration(
                            hintText: 'Rechercher un document…',
                            prefixIcon: const Icon(Icons.search, size: 20),
                            filled: true,
                            fillColor: colors.surface,
                            enabledBorder: border,
                            border: border,
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final category in [null, ...categories])
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    label: Text(category?.name ?? 'Tous'),
                                    showCheckmark: false,
                                    selected:
                                        category?.id == selectedCategoryId,
                                    onSelected: (_) => setState(
                                      () => selectedCategoryId = category?.id,
                                    ),
                                    backgroundColor: colors.surface,
                                    selectedColor: Color.alphaBlend(
                                      PulseTheme.blue.withValues(alpha: .2),
                                      colors.surface,
                                    ),
                                    labelStyle: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color:
                                              category?.id == selectedCategoryId
                                              ? colors.primary
                                              : colors.onSurfaceVariant,
                                          fontWeight: FontWeight.w700,
                                        ),
                                    side: BorderSide.none,
                                    shape: const StadiumBorder(),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Tous les documents',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (!loading && errorMessage == null)
                              Text(
                                '${filteredDocs.length} ressource${filteredDocs.length > 1 ? 's' : ''}',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colors.primary,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                    );
                  }
                  if (loading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (errorMessage != null || filteredDocs.isEmpty) {
                    return Column(
                      children: [
                        Text(
                          errorMessage ??
                              (documents.isEmpty
                                  ? 'Aucune ressource disponible.'
                                  : 'Aucun document ne correspond à ta recherche.'),
                        ),
                        TextButton(
                          onPressed: loadDocuments,
                          child: Text(
                            errorMessage != null ? 'Réessayer' : 'Actualiser',
                          ),
                        ),
                      ],
                    );
                  }
                  final doc = filteredDocs[index - 1];
                  final category = doc.categoryName.trim();
                  final isMedical = category
                      .toLowerCase()
                      .replaceAll('é', 'e')
                      .contains('medical');
                  final accent = doc.isLink
                      ? accents.last
                      : isMedical
                      ? accents.first
                      : colors.primary;
                  final format = doc.isLink
                      ? 'Lien externe'
                      : doc.isPdf
                      ? 'PDF'
                      : doc.originalFilename;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      onTap: () => openDocument(doc),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: .14),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          doc.isLink
                              ? Icons.north_east
                              : Icons.description_outlined,
                          color: accent,
                        ),
                      ),
                      title: Text(
                        doc.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        [
                          category,
                          format,
                        ].where((value) => value.isNotEmpty).join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      trailing: Icon(
                        Icons.north_east,
                        size: 20,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
