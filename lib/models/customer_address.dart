class CustomerAddress {
  final String id;
  final String userId;
  final String label;
  final String address;
  final double latitude;
  final double longitude;
  final bool isDefault;

  const CustomerAddress({
    required this.id,
    required this.userId,
    required this.label,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.isDefault,
  });
}
