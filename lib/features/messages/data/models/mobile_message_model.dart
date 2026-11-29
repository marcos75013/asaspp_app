class MobileMessageModel {
  final int id;
  final String title;
  final String content;
  final String? signature;
  final int? signatureMembershipId;
  final String? signatureAvatarUrl;
  final DateTime? publishedAt;
  final String? authorFirstName;
  final String? authorLastName;
  final String? authorAvatarUrl;
  final DateTime createdAt;

  const MobileMessageModel({
    required this.id,
    required this.title,
    required this.content,
    this.signature,
    this.signatureMembershipId,
    this.signatureAvatarUrl,
    this.publishedAt,
    this.authorFirstName,
    this.authorLastName,
    this.authorAvatarUrl,
    required this.createdAt,
  });

  String get authorName {
    return [
      authorFirstName,
      authorLastName,
    ].whereType<String>().where((value) => value.trim().isNotEmpty).join(' ');
  }

  String get displayName {
    final name = signature?.trim() ?? '';
    if (name.isNotEmpty) return name;
    return authorName.isNotEmpty ? authorName : 'Le club';
  }

  String? get displayAvatarUrl {
    if (signatureMembershipId != null || signatureAvatarUrl != null) {
      return signatureAvatarUrl;
    }
    final name = signature?.trim() ?? '';
    // A historical free-text signature can name someone other than the editor.
    if (name.isNotEmpty && name.toLowerCase() != authorName.toLowerCase()) {
      return null;
    }
    return authorAvatarUrl;
  }

  DateTime? get publicationDate =>
      publishedAt ?? (createdAt.millisecondsSinceEpoch == 0 ? null : createdAt);

  factory MobileMessageModel.fromJson(Map<String, dynamic> json) {
    return MobileMessageModel(
      id: json['id'] ?? 0,
      title: json['title'] ?? '',
      content: json['content'] ?? '',
      signature: json['signature'] as String?,
      signatureMembershipId: (json['signatureMembershipId'] as num?)?.toInt(),
      signatureAvatarUrl: json['signatureAvatarUrl'] as String?,
      publishedAt: DateTime.tryParse(json['publishedAt'] as String? ?? ''),
      authorFirstName: json['authorFirstName'],
      authorLastName: json['authorLastName'],
      authorAvatarUrl: json['createdByAvatarUrl'] as String?,
      createdAt:
          DateTime.tryParse(json['createdAt'] ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
