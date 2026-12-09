class PaymentMethod {
  final String id;
  final String userId;

  /// 'efectivo' o 'qr' (ver PaymentKinds).
  final String kind;
  final String label;

  /// Solo para QR: Nequi, Daviplata, Bancolombia, Otro.
  final String? provider;
  final bool isDefault;

  const PaymentMethod({
    required this.id,
    required this.userId,
    required this.kind,
    required this.label,
    this.provider,
    required this.isDefault,
  });
}
