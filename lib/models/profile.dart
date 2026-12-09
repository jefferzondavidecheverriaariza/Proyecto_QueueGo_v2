class Profile {
  final String id;
  final String fullName;
  final String? documentType;
  final String? documentNumber;
  final String? phone;
  final String email;
  final String role;
  final String? avatarUrl;
  final bool active;

  const Profile({
    required this.id,
    required this.fullName,
    this.documentType,
    this.documentNumber,
    this.phone,
    required this.email,
    required this.role,
    this.avatarUrl,
    required this.active,
  });

  String get firstName {
    final parts = fullName.trim().split(' ');
    return parts.isEmpty || parts.first.isEmpty ? fullName : parts.first;
  }

  Profile copyWith({
    String? fullName,
    String? documentType,
    String? documentNumber,
    String? phone,
    String? avatarUrl,
  }) {
    return Profile(
      id: id,
      fullName: fullName ?? this.fullName,
      documentType: documentType ?? this.documentType,
      documentNumber: documentNumber ?? this.documentNumber,
      phone: phone ?? this.phone,
      email: email,
      role: role,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      active: active,
    );
  }
}
