class MobileUserModel {
  final int id;
  final String email;
  final String firstName;
  final String lastName;
  final String? phone;
  final String? avatarUrl;
  final DateTime? birthDate;
  final bool shareBirthday;
  final bool profileSetupPending;

  const MobileUserModel({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    this.phone,
    this.avatarUrl,
    this.birthDate,
    this.shareBirthday = false,
    this.profileSetupPending = false,
  });

  factory MobileUserModel.fromJson(Map<String, dynamic> json) {
    return MobileUserModel(
      id: json['id'] ?? 0,
      email: json['email'] ?? '',
      firstName: json['firstName'] ?? '',
      lastName: json['lastName'] ?? '',
      phone: json['phone'],
      avatarUrl: json['avatarUrl'],
      birthDate: DateTime.tryParse(json['birthDate'] as String? ?? ''),
      shareBirthday: json['shareBirthday'] == true,
      profileSetupPending: json['profileSetupPending'] == true,
    );
  }
}
