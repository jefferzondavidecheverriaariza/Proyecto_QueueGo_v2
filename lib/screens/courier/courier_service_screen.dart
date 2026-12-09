import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/utils/formatters.dart';
import '../../models/courier_dashboard.dart';
import '../../models/courier_service.dart';
import '../../services/image_service.dart';
import '../../services/maps_launcher.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/delivery_feedback.dart';
import '../../widgets/location_map.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/neon/neon_button.dart';
import '../chat/chat_conversation_screen.dart';

/// Detalle de un servicio para el repartidor: acciones de cada etapa,
/// navegación, contacto y confirmación de entrega (código + fotografía).
class CourierServiceScreen extends StatefulWidget {
  final CourierService service;
  final ValueNotifier<CourierDashboardData?> data;

  const CourierServiceScreen({
    super.key,
    required this.service,
    required this.data,
  });

  @override
  State<CourierServiceScreen> createState() => _CourierServiceScreenState();
}

class _CourierServiceScreenState extends State<CourierServiceScreen> {
  final _courier = ServiceLocator.courier;
  final _launcher = const MapsLauncher();

  late CourierService _service;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _service = widget.service;
  }

  Future<void> _reload() async {
    final id = _service.request.id;

    for (final history in [false, true]) {
      final list = await _courier.myServices(history: history);
      final match = list.where((s) => s.request.id == id);
      if (match.isNotEmpty) {
        if (mounted) setState(() => _service = match.first);
        return;
      }
    }
  }

  Future<void> _run(
    Future<void> Function() action,
    String successMessage,
  ) async {
    setState(() => _busy = true);

    try {
      await action();
      await _reload();
      if (mounted) AppFeedback.success(context, successMessage);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _navigate(double lat, double lng) async {
    try {
      await _launcher.navigateTo(lat, lng);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _call(String phone) async {
    try {
      await _launcher.call(phone);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _openServiceChat() async {
    try {
      final threadId = await ServiceLocator.facade.openServiceChat(
        _service.request.id,
      );
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => ChatConversationScreen(
            threadId: threadId,
            title: _service.requesterName ?? 'Chat del servicio',
          ),
        ),
      );
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _showMyQr() async {
    final path = widget.data.value?.qrImagePath;

    if (path == null) {
      AppFeedback.info(
        context,
        'Aún no has registrado tu QR. Hazlo en Perfil > Mi QR de pago.',
      );
      return;
    }

    try {
      final url = await _courier.privateImageUrl(
        StorageBuckets.courierQr,
        path,
      );

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            'Mi QR${(widget.data.value?.qrProvider ?? '').isEmpty ? '' : ' · ${widget.data.value!.qrProvider}'}',
          ),
          content: Image.network(url, fit: BoxFit.contain),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _confirmDelivery() async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _DeliverySheet(
        requestId: _service.request.id,
        paymentMethod: _service.request.paymentMethod,
        amount: _service.request.servicePrice,
      ),
    );

    if (done == true) {
      setState(() => _busy = true);
      try {
        await _reload();
        if (mounted) await showDeliverySuccessDialog(context);
      } catch (e) {
        if (mounted) AppFeedback.error(context, e);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  Widget? _mainAction() {
    final id = _service.request.id;

    switch (_service.request.status) {
      case ServiceStatus.asignado:
        return NeonButton.icon(
          onPressed: _busy
              ? null
              : () => _run(
                  () => _courier.acceptService(id),
                  'Servicio aceptado.',
                ),
          icon: const Icon(Icons.check),
          label: const Text('Aceptar servicio'),
        );
      case ServiceStatus.aceptado:
        return NeonButton.icon(
          onPressed: _busy
              ? null
              : () => _run(
                  () => _courier.advanceService(id, ServiceStatus.enCamino),
                  'Vas en camino a recoger.',
                ),
          icon: const Icon(Icons.two_wheeler_outlined),
          label: const Text('Voy en camino a recoger'),
        );
      case ServiceStatus.enCamino:
        return NeonButton.icon(
          onPressed: _busy
              ? null
              : () => _run(
                  () => _courier.advanceService(id, ServiceStatus.enEntrega),
                  'Pedido recogido. Ahora vas en camino a la entrega.',
                ),
          icon: const Icon(Icons.inventory_2_outlined),
          label: const Text('Pedido recogido · voy a entregar'),
        );
      case ServiceStatus.recogido:
        return NeonButton.icon(
          onPressed: _busy
              ? null
              : () => _run(
                  () => _courier.advanceService(id, ServiceStatus.enEntrega),
                  'Vas en camino a la entrega.',
                ),
          icon: const Icon(Icons.local_shipping_outlined),
          label: const Text('Voy a entregar'),
        );
      case ServiceStatus.enEntrega:
        return NeonButton.icon(
          onPressed: _busy ? null : _confirmDelivery,
          icon: const Icon(Icons.verified_outlined),
          label: const Text('Confirmar entrega'),
        );
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = _service.request;
    final action = _mainAction();
    final isCash = r.paymentMethod != PaymentKinds.qr;

    return Scaffold(
      appBar: AppBar(title: Text(r.serviceName ?? 'Servicio')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        Formatters.cop(r.servicePrice),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    StatusChip(status: r.status),
                  ],
                ),
                const SizedBox(height: 14),
                LocationMap(
                  pins: [
                    MapPin(
                      latitude: r.pickupLatitude,
                      longitude: r.pickupLongitude,
                      icon: Icons.location_on,
                      color: Colors.green,
                      label: 'Recogida',
                    ),
                    MapPin(
                      latitude: r.deliveryLatitude,
                      longitude: r.deliveryLongitude,
                      icon: Icons.flag_rounded,
                      color: Colors.red,
                      label: 'Entrega',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _Place(
                  icon: Icons.location_on,
                  color: Colors.green,
                  title: 'Recogida',
                  address: r.pickupAddress,
                  contactLabel: 'Entrega',
                  contactName: r.pickupContactName,
                  onNavigate: () =>
                      _navigate(r.pickupLatitude, r.pickupLongitude),
                ),
                const SizedBox(height: 10),
                _Place(
                  icon: Icons.flag_rounded,
                  color: Colors.red,
                  title: 'Entrega',
                  address: r.deliveryAddress,
                  contactLabel: 'Recibe',
                  contactName: r.deliveryContactName,
                  onNavigate: () =>
                      _navigate(r.deliveryLatitude, r.deliveryLongitude),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Distancia: ${Formatters.km(r.distanceKm)}'),
                      if ((r.notes ?? '').isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text('Información: ${r.notes}'),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        isCash
                            ? 'Pago: efectivo. Cobra ${Formatters.cop(r.servicePrice)}.'
                            : 'Pago: QR. Muestra tu QR y confirma que recibiste el pago.',
                      ),
                      if (!isCash)
                        TextButton.icon(
                          onPressed: _showMyQr,
                          icon: const Icon(Icons.qr_code_2_rounded),
                          label: const Text('Mostrar mi QR'),
                        ),
                      if (_service.requesterName != null) ...[
                        const Divider(height: 22),
                        Row(
                          children: [
                            const Icon(Icons.person_outline),
                            const SizedBox(width: 8),
                            Expanded(child: Text(_service.requesterName!)),
                            if ((_service.requesterPhone ?? '').isNotEmpty)
                              IconButton(
                                tooltip: 'Llamar',
                                icon: const Icon(Icons.call_outlined),
                                onPressed: () =>
                                    _call(_service.requesterPhone!),
                              ),
                          ],
                        ),
                      ],
                      if (r.isActive)
                        TextButton.icon(
                          onPressed: _openServiceChat,
                          icon: const Icon(Icons.chat_bubble_outline_rounded),
                          label: const Text('Chat con cliente'),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (_busy)
                  const Center(child: CircularProgressIndicator())
                else if (action != null)
                  action
                else
                  Center(
                    child: Text(
                      r.isCompleted
                          ? 'Servicio completado.'
                          : 'Este servicio ya no tiene acciones pendientes.',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Place extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String address;
  final String contactLabel;
  final String? contactName;
  final VoidCallback onNavigate;

  const _Place({
    required this.icon,
    required this.color,
    required this.title,
    required this.address,
    required this.contactLabel,
    required this.contactName,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.bodySmall),
                Text(
                  address,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if ((contactName ?? '').isNotEmpty)
                  Text(
                    '$contactLabel: $contactName',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'Navegar',
            icon: const Icon(Icons.navigation_outlined),
            onPressed: onNavigate,
          ),
        ],
      ),
    );
  }
}

/// Código de confirmación + fotografía de evidencia.
class _DeliverySheet extends StatefulWidget {
  final String requestId;
  final String? paymentMethod;
  final double amount;

  const _DeliverySheet({
    required this.requestId,
    required this.paymentMethod,
    required this.amount,
  });

  @override
  State<_DeliverySheet> createState() => _DeliverySheetState();
}

class _DeliverySheetState extends State<_DeliverySheet> {
  final _courier = ServiceLocator.courier;
  final _code = TextEditingController();

  PickedImage? _photo;
  bool _saving = false;
  bool _paymentReceived = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    try {
      final photo = await _courier.takeEvidencePhoto();
      if (photo != null && mounted) setState(() => _photo = photo);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _confirm() async {
    final code = _code.text.trim();

    if (code.length < 4) {
      setState(() => _error = 'Ingresa el código que te da el cliente.');
      return;
    }

    if (_photo == null) {
      setState(() => _error = 'Toma la fotografía de evidencia.');
      return;
    }

    if (!_paymentReceived) {
      setState(() => _error = 'Confirma que recibiste el pago del servicio.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await _courier.confirmDelivery(
        requestId: widget.requestId,
        code: code,
        photo: _photo!.bytes,
        photoContentType: _photo!.contentType,
        paymentReceived: _paymentReceived,
      );

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Confirmar entrega',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Pídele el código de entrega al cliente y toma una foto como evidencia.',
            ),
            const SizedBox(height: 8),
            Text(
              'Pago: ${PaymentKinds.label(widget.paymentMethod)} · '
              '${Formatters.cop(widget.amount)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _paymentReceived,
              onChanged: _saving
                  ? null
                  : (value) =>
                        setState(() => _paymentReceived = value ?? false),
              title: const Text('Confirmo que recibí el pago'),
              subtitle: const Text(
                'Verifica el efectivo o la transferencia antes de confirmar.',
              ),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium?.copyWith(
                letterSpacing: 8,
                fontWeight: FontWeight.w800,
              ),
              decoration: const InputDecoration(
                labelText: 'Código de entrega',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            if (_photo != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.memory(
                  _photo!.bytes,
                  height: 180,
                  fit: BoxFit.cover,
                ),
              ),
            NeonButton.icon(
              outlined: true,
              onPressed: _saving ? null : _takePhoto,
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(_photo == null ? 'Tomar fotografía' : 'Repetir foto'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 14),
            NeonButton(
              onPressed: _saving ? null : _confirm,
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Text('Confirmar y completar'),
            ),
          ],
        ),
      ),
    );
  }
}
