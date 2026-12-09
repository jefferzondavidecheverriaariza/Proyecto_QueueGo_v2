import '../core/utils/json_utils.dart';

class CentralCompanySettings {
  final String legalName;
  final String nit;
  final String address;
  final String city;
  final String phone;
  final String email;
  final String signerName;
  final String signerTitle;

  const CentralCompanySettings({
    this.legalName = '',
    this.nit = '',
    this.address = '',
    this.city = '',
    this.phone = '',
    this.email = '',
    this.signerName = '',
    this.signerTitle = '',
  });

  factory CentralCompanySettings.fromMap(Map<String, dynamic> map) =>
      CentralCompanySettings(
        legalName: map['legal_name'] as String? ?? '',
        nit: map['nit'] as String? ?? '',
        address: map['address'] as String? ?? '',
        city: map['city'] as String? ?? '',
        phone: map['phone'] as String? ?? '',
        email: map['email'] as String? ?? '',
        signerName: map['signer_name'] as String? ?? '',
        signerTitle: map['signer_title'] as String? ?? '',
      );

  Map<String, dynamic> toRpcParams() => {
    'p_legal_name': legalName,
    'p_nit': nit,
    'p_address': address,
    'p_city': city,
    'p_phone': phone,
    'p_email': email,
    'p_signer_name': signerName,
    'p_signer_title': signerTitle,
  };
}

class CourierCertificateData {
  final String courierName;
  final String? documentType;
  final String? documentNumber;
  final int completedCount;
  final DateTime? firstCompletedAt;
  final DateTime? lastCompletedAt;
  final CentralCompanySettings company;

  const CourierCertificateData({
    required this.courierName,
    this.documentType,
    this.documentNumber,
    required this.completedCount,
    this.firstCompletedAt,
    this.lastCompletedAt,
    required this.company,
  });

  factory CourierCertificateData.fromMap(Map<String, dynamic> map) {
    final company = JsonUtils.asMap(map['company']);
    return CourierCertificateData(
      courierName: map['courier_name'] as String? ?? '',
      documentType: map['document_type'] as String?,
      documentNumber: map['document_number'] as String?,
      completedCount: JsonUtils.integer(map['completed_count']),
      firstCompletedAt: JsonUtils.date(map['first_completed_at']),
      lastCompletedAt: JsonUtils.date(map['last_completed_at']),
      company: CentralCompanySettings.fromMap(company),
    );
  }
}
