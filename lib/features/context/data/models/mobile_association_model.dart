import 'association_role.dart';

class MobileAssociationModel {
  final int associationId;
  final String associationName;
  final String? logoUrl;
  final String? navigationImageUrl;
  final AssociationRole role;
  final List<String> modules;
  final String? type;
  final bool diveAcademyEnabled;

  const MobileAssociationModel({
    required this.associationId,
    required this.associationName,
    this.logoUrl,
    this.navigationImageUrl,
    required this.role,
    required this.modules,
    this.type,
    this.diveAcademyEnabled = false,
  });

  factory MobileAssociationModel.fromJson(Map<String, dynamic> json) {
    final roles = List<String>.from(json['roles'] ?? []);

    return MobileAssociationModel(
      associationId: json['associationId'] ?? json['id'] ?? 0,
      associationName: json['associationName'] ?? json['name'] ?? '',
      logoUrl: json['logoUrl'],
      navigationImageUrl:
          json['navigationImageUrl'] as String? ??
          json['navigationIconUrl'] as String?,
      role: associationRoleFromJson(
        json['role'] ?? (roles.isNotEmpty ? roles.first : 'MEMBER'),
      ),
      modules: List<String>.from(json['modules'] ?? []),
      type: json['type'],
      diveAcademyEnabled: json['diveAcademyEnabled'] == true,
    );
  }
}
