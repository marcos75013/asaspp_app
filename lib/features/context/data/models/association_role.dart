enum AssociationRole { admin, coach, member }

AssociationRole associationRoleFromJson(String value) {
  switch (value.toUpperCase()) {
    case 'ADMIN':
      return AssociationRole.admin;
    case 'COACH':
      return AssociationRole.coach;
    case 'MEMBER':
    default:
      return AssociationRole.member;
  }
}

extension AssociationRoleExtension on AssociationRole {
  bool get canTrackFootball =>
      this == AssociationRole.coach || this == AssociationRole.admin;

  String get label {
    switch (this) {
      case AssociationRole.admin:
        return 'Admin';
      case AssociationRole.coach:
        return 'Coach';
      case AssociationRole.member:
        return 'Membre';
    }
  }
}
