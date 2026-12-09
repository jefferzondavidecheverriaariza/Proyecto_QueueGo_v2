class BusinessProfile {
  final String id;
  final String userId;
  final String? nit;
  final String legalName;
  final String? commercialName;
  final String? address;
  final String? description;
  final String? logoUrl;
  final String verificationStatus;

  const BusinessProfile({
    required this.id,
    required this.userId,
    this.nit,
    required this.legalName,
    this.commercialName,
    this.address,
    this.description,
    this.logoUrl,
    required this.verificationStatus,
  });

  String get displayName =>
      (commercialName != null && commercialName!.trim().isNotEmpty)
          ? commercialName!
          : legalName;

  bool get isApproved => verificationStatus == 'aprobado';
}
