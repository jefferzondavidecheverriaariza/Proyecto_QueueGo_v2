/// Tipo de servicio disponible (tabla delivery_services).
class DeliveryService {
  final String id;
  final String name;
  final String? description;
  final String priceMode;
  final double basePrice;
  final double pricePerKm;
  final int includedMinutes;
  final int extraIntervalMinutes;
  final double extraIntervalPrice;
  final bool isActive;

  const DeliveryService({
    required this.id,
    required this.name,
    this.description,
    required this.priceMode,
    required this.basePrice,
    required this.pricePerKm,
    required this.includedMinutes,
    required this.extraIntervalMinutes,
    required this.extraIntervalPrice,
    required this.isActive,
  });

  /// "Otros servicios" no se muestra por ahora (requisito del proyecto).
  bool get isHiddenForUsers => name.toLowerCase().contains('otros');
}
