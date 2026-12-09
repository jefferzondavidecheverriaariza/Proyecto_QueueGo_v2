import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/utils/formatters.dart';
import '../../models/service_request.dart';
import '../../models/tracking_info.dart';
import '../../patterns/behavioral/observer/order_observer.dart';
import '../../services/maps_launcher.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/delivery_feedback.dart';
import '../../widgets/prompt_dialogs.dart';
import '../../widgets/location_map.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/neon/neon_button.dart';
import '../chat/chat_conversation_screen.dart';

/// Seguimiento de un servicio (cliente y negocio): estado, repartidor,
/// mapa, código de entrega y QR de pago del repartidor.
class ServiceTrackingScreen extends StatefulWidget {
  final String requestId;

  const ServiceTrackingScreen({super.key, required this.requestId});

  @override
  State<ServiceTrackingScreen> createState() => _ServiceTrackingScreenState();
}

class _ServiceTrackingScreenState extends State<ServiceTrackingScreen> {
  static const List<String> _steps = [
    ServiceStatus.pendiente,
    ServiceStatus.asignado,
    ServiceStatus.enCamino,
    ServiceStatus.enEntrega,
    ServiceStatus.completado,
  ];

  final _facade = ServiceLocator.facade;
  final _launcher = const MapsLauncher();

  final ServiceStatusSubject _subject = ServiceStatusSubject();

  ServiceRequest? _request;
  TrackingInfo? _info;
  String? _qrUrl;
  String? _loadedQrPath;

  bool _loading = true;
  bool _failed = false;
  bool _busy = false;
  bool _retrying = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();

    // OBSERVER: avisa en pantalla cada vez que cambia el estado.
    _subject.attach(
      InAppNotificationObserver((message) {
        if (mounted) AppFeedback.info(context, message);
      }),
    );

    _load();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      final request = _request;
      if (request != null && !request.isActive) return;
      _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }

    try {
      final row = await _facade.requestById(widget.requestId);
      if (row == null) throw StateError('no encontrado');

      final request = ServiceRequest.fromMap(row);
      final info = await _facade.trackingInfo(widget.requestId);

      _subject.publish(request.id, request.status);

      // Si sigue esperando repartidor, se reintenta la asignación automática.
      if ((request.status == ServiceStatus.pendiente ||
              request.status == ServiceStatus.pagado) &&
          !_retrying) {
        _retrying = true;
        _facade
            .retryAssignment(request.id)
            .whenComplete(() => _retrying = false);
      }

      if (!mounted) return;

      setState(() {
        _request = request;
        _info = info;
        _loading = false;
        _failed = false;
      });

      _loadQr(request, info);
    } catch (_) {
      if (!mounted) return;
      if (_request == null) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _loadQr(ServiceRequest request, TrackingInfo info) async {
    final path = info.courierQrPath;

    if (request.paymentMethod != PaymentKinds.qr ||
        path == null ||
        path == _loadedQrPath ||
        !request.isActive) {
      return;
    }

    _loadedQrPath = path;

    try {
      final url = await _facade.privateImageUrl(StorageBuckets.courierQr, path);
      if (mounted) setState(() => _qrUrl = url);
    } catch (_) {
      _loadedQrPath = null;
    }
  }

  bool get _canCancel {
    final status = _request?.status;
    return status == ServiceStatus.pendiente ||
        status == ServiceStatus.pagado ||
        status == ServiceStatus.asignado;
  }

  Future<void> _cancel() async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'Cancelar servicio',
      message: '¿Seguro que quieres cancelar este servicio?',
      confirmLabel: 'Cancelar servicio',
    );

    if (!ok) return;

    setState(() => _busy = true);

    try {
      await _facade.cancelService(widget.requestId);
      await _load(silent: true);
      if (mounted) AppFeedback.success(context, 'Servicio cancelado.');
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reportIncident() async {
    final text = await showTextPrompt(
      context,
      title: 'Reportar un problema',
      hint: 'Cuéntanos qué pasó con este servicio',
      minLength: 5,
      maxLength: 400,
    );

    if (text == null || !mounted) return;

    try {
      await _facade.reportIncident(widget.requestId, text);
      if (mounted) {
        AppFeedback.success(context, 'Reporte enviado a Central. Gracias.');
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _showServiceDetails(ServiceRequest request) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Información del servicio',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 12),
              _Details(request: request),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _call(String phone) async {
    try {
      await _launcher.call(phone);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _openServiceChat(
    ServiceRequest request,
    TrackingInfo info,
  ) async {
    try {
      final threadId = await _facade.openServiceChat(request.id);
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => ChatConversationScreen(
            threadId: threadId,
            title: info.courierName ?? 'Chat del servicio',
          ),
        ),
      );
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _submitRating({
    required int stars,
    required bool wasFast,
    required bool wasCareful,
  }) async {
    try {
      await _facade.rateCourier(
        requestId: widget.requestId,
        stars: stars,
        wasFast: wasFast,
        wasCareful: wasCareful,
      );
      await _load(silent: true);
      if (mounted) AppFeedback.success(context, 'Gracias por calificar.');
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = _request;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Seguimiento'),
        actions: [
          if (request != null)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'incident') _reportIncident();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'incident',
                  child: Text('Reportar un problema'),
                ),
              ],
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed || request == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 48),
                  const SizedBox(height: 12),
                  const Text('No pudimos cargar el servicio.'),
                  TextButton(onPressed: _load, child: const Text('Reintentar')),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: _content(context, request),
                  ),
                ),
              ),
            ),
    );
  }

  List<Widget> _content(BuildContext context, ServiceRequest request) {
    final theme = Theme.of(context);
    final info = _info;

    return [
      Row(
        children: [
          Expanded(
            child: Text(
              request.serviceName ?? 'Servicio',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          StatusChip(status: _clientStatus(request.status)),
        ],
      ),
      const SizedBox(height: 16),
      if (request.isActive) ...[
        DeliveryMotionBanner(
          title: _motionTitle(request.status),
          message: _motionMessage(request.status),
        ),
        const SizedBox(height: 16),
      ],
      if (request.isCancelled)
        _Banner(
          icon: Icons.cancel_outlined,
          color: theme.colorScheme.error,
          text: 'Este servicio fue cancelado.',
        )
      else
        _Timeline(steps: _steps, current: request.status),
      const SizedBox(height: 16),
      LocationMap(
        pins: [
          MapPin(
            latitude: request.pickupLatitude,
            longitude: request.pickupLongitude,
            icon: Icons.location_on,
            color: Colors.green,
            label: 'Recogida',
          ),
          MapPin(
            latitude: request.deliveryLatitude,
            longitude: request.deliveryLongitude,
            icon: Icons.flag_rounded,
            color: Colors.red,
            label: 'Entrega',
          ),
          if (info != null && info.hasLocation && request.isActive)
            MapPin(
              latitude: info.courierLatitude!,
              longitude: info.courierLongitude!,
              icon: Icons.two_wheeler_rounded,
              color: theme.colorScheme.primary,
              label: 'Repartidor',
            ),
        ],
      ),
      if (info != null && info.hasLocation && info.locationUpdatedAt != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Ubicación del repartidor: ${Formatters.dateTime(info.locationUpdatedAt!)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        ),
      const SizedBox(height: 16),
      if (request.isActive && (info?.deliveryCode ?? '').isNotEmpty)
        _CodeCard(code: info!.deliveryCode!),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => _showServiceDetails(request),
          icon: const Icon(Icons.info_outline_rounded),
          label: const Text('Información del servicio'),
        ),
      ),
      if (info != null && info.hasCourier && !request.isCancelled) ...[
        const SizedBox(height: 16),
        _CourierCard(
          info: info,
          onCall: _call,
          onChat: request.isActive
              ? () => _openServiceChat(request, info)
              : null,
        ),
      ],
      if (request.paymentMethod == PaymentKinds.qr &&
          request.isActive &&
          _qrUrl != null) ...[
        const SizedBox(height: 16),
        _QrCard(url: _qrUrl!, info: info!),
      ],
      if (request.isCompleted &&
          request.paymentStatus == 'pagado' &&
          info?.hasCourier == true) ...[
        const SizedBox(height: 16),
        if (info!.ratingSubmitted)
          const _RatingSubmittedCard()
        else
          _RatingCard(onSubmit: _submitRating),
      ],
      if (_canCancel) ...[
        const SizedBox(height: 20),
        NeonButton.icon(
          outlined: true,
          onPressed: _busy ? null : _cancel,

          icon: const Icon(Icons.close),
          label: const Text('Cancelar servicio'),
        ),
      ],
    ];
  }

  String _clientStatus(String status) {
    if (status == ServiceStatus.aceptado) return ServiceStatus.asignado;
    if (status == ServiceStatus.recogido) return ServiceStatus.enEntrega;
    return status;
  }

  String _motionTitle(String status) {
    if (status == ServiceStatus.pendiente || status == ServiceStatus.pagado) {
      return 'Buscando repartidor';
    }
    if (status == ServiceStatus.asignado || status == ServiceStatus.aceptado) {
      return '¡Repartidor asignado!';
    }
    if (status == ServiceStatus.enCamino) {
      return 'Repartidor en camino a recoger';
    }
    return 'En camino a la entrega';
  }

  String _motionMessage(String status) {
    if (status == ServiceStatus.pendiente || status == ServiceStatus.pagado) {
      return 'Te avisaremos cuando tome el servicio.';
    }
    if (status == ServiceStatus.asignado || status == ServiceStatus.aceptado) {
      return 'Tu pedido ya está en manos del repartidor.';
    }
    if (status == ServiceStatus.enCamino) {
      return 'El repartidor va por tu pedido.';
    }
    return 'Tu pedido va rumbo a su destino.';
  }
}

class _Timeline extends StatelessWidget {
  final List<String> steps;
  final String current;

  const _Timeline({required this.steps, required this.current});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // "pendiente" aún no entró al flujo: ningún paso completado.
    final visibleCurrent = current == ServiceStatus.aceptado
        ? ServiceStatus.asignado
        : current == ServiceStatus.recogido
        ? ServiceStatus.enEntrega
        : current == ServiceStatus.pagado
        ? ServiceStatus.pendiente
        : current;
    final currentIndex = steps.indexOf(visibleCurrent);
    const icons = [
      Icons.search_rounded,
      Icons.person_pin_circle_outlined,
      Icons.two_wheeler_rounded,
      Icons.local_shipping_outlined,
      Icons.flag_rounded,
    ];
    const labels = [
      'Buscando',
      'Repartidor asignado',
      'Rumbo a recoger',
      'En camino a la entrega',
      'Entregado',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++)
          SizedBox(
            height: 34,
            child: Row(
              children: [
                SizedBox(
                  width: 30,
                  child: Icon(
                    icons[i],
                    size: 20,
                    color: i <= currentIndex
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outlineVariant,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    labels[i],
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: i == currentIndex
                          ? FontWeight.w800
                          : FontWeight.w500,
                      color: i <= currentIndex
                          ? null
                          : theme.colorScheme.outline,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CodeCard extends StatelessWidget {
  final String code;

  const _CodeCard({required this.code});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text('Código de entrega', style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          Text(
            code,
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w900,
              letterSpacing: 10,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Díselo al repartidor solo cuando tengas tu pedido en la mano.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _RatingCard extends StatefulWidget {
  final Future<void> Function({
    required int stars,
    required bool wasFast,
    required bool wasCareful,
  })
  onSubmit;

  const _RatingCard({required this.onSubmit});

  @override
  State<_RatingCard> createState() => _RatingCardState();
}

class _RatingCardState extends State<_RatingCard> {
  int _stars = 0;
  bool _wasFast = false;
  bool _wasCareful = false;
  bool _sending = false;
  String? _error;

  Future<void> _submit() async {
    if (_stars == 0) {
      setState(() => _error = 'Selecciona de 1 a 5 estrellas.');
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.onSubmit(
        stars: _stars,
        wasFast: _wasFast,
        wasCareful: _wasCareful,
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Califica al repartidor',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            const Text('¿Cómo fue tu experiencia?'),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var star = 1; star <= 5; star++)
                  IconButton(
                    tooltip: '$star ${star == 1 ? 'estrella' : 'estrellas'}',
                    onPressed: _sending
                        ? null
                        : () => setState(() => _stars = star),
                    icon: Icon(
                      star <= _stars
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: Colors.amber,
                      size: 32,
                    ),
                  ),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                FilterChip(
                  label: const Text('Fue rápido'),
                  selected: _wasFast,
                  onSelected: _sending
                      ? null
                      : (value) => setState(() => _wasFast = value),
                ),
                FilterChip(
                  label: const Text('Fue cuidadoso'),
                  selected: _wasCareful,
                  onSelected: _sending
                      ? null
                      : (value) => setState(() => _wasCareful = value),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _sending ? null : _submit,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded),
                label: const Text('Enviar calificación'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RatingSubmittedCard extends StatelessWidget {
  const _RatingSubmittedCard();

  @override
  Widget build(BuildContext context) {
    return const Card(
      elevation: 0,
      child: ListTile(
        leading: Icon(Icons.stars_rounded, color: Colors.amber),
        title: Text('Gracias por calificar al repartidor.'),
      ),
    );
  }
}

class _CourierCard extends StatelessWidget {
  final TrackingInfo info;
  final Future<void> Function(String phone) onCall;
  final VoidCallback? onChat;

  const _CourierCard({
    required this.info,
    required this.onCall,
    required this.onChat,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final vehicle = [
      if ((info.vehicleType ?? '').isNotEmpty) info.vehicleType!,
      if ((info.vehiclePlate ?? '').isNotEmpty) info.vehiclePlate!,
    ].join(' · ');

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.two_wheeler_rounded)),
        title: Text(info.courierName ?? 'Repartidor'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(vehicle.isEmpty ? 'Tu repartidor' : vehicle),
            const SizedBox(height: 3),
            Row(
              children: [
                const Icon(Icons.star_rounded, color: Colors.amber, size: 16),
                const SizedBox(width: 3),
                Text(
                  info.courierRating == null
                      ? 'Sin calificaciones'
                      : '${info.courierRating!.toStringAsFixed(1)} '
                            '(${info.courierRatingCount})',
                ),
              ],
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onChat != null)
              IconButton(
                tooltip: 'Abrir chat',
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                onPressed: onChat,
              ),
            if ((info.courierPhone ?? '').isNotEmpty)
              IconButton(
                tooltip: 'Llamar',
                icon: const Icon(Icons.call_outlined),
                onPressed: () => onCall(info.courierPhone!),
              ),
          ],
        ),
      ),
    );
  }
}

class _QrCard extends StatelessWidget {
  final String url;
  final TrackingInfo info;

  const _QrCard({required this.url, required this.info});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Text(
            'Pagar con QR${(info.courierQrProvider ?? '').isEmpty ? '' : ' · ${info.courierQrProvider}'}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              url,
              height: 220,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No pudimos mostrar el QR.'),
              ),
            ),
          ),
          if ((info.courierQrReference ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Referencia: ${info.courierQrReference}'),
          ],
          const SizedBox(height: 8),
          Text(
            'Escanear el QR no verifica el pago automáticamente: '
            'queda como pago reportado hasta que el repartidor lo confirme.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Details extends StatelessWidget {
  final ServiceRequest request;

  const _Details({required this.request});

  Widget _row(BuildContext context, String label, String value) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          _row(context, 'Recogida', request.pickupAddress),
          if ((request.pickupContactName ?? '').isNotEmpty)
            _row(context, 'Quien entrega', request.pickupContactName!),
          _row(context, 'Entrega', request.deliveryAddress),
          if ((request.deliveryContactName ?? '').isNotEmpty)
            _row(context, 'Quien recibe', request.deliveryContactName!),
          _row(context, 'Distancia', Formatters.km(request.distanceKm)),
          if (request.notes != null && request.notes!.isNotEmpty)
            _row(context, 'Información', request.notes!),
          _row(
            context,
            'Pago',
            '${PaymentKinds.label(request.paymentMethod)} · '
                '${request.paymentStatus}',
          ),
          _row(context, 'Valor', Formatters.cop(request.servicePrice)),
          _row(context, 'Solicitado', Formatters.dateTime(request.createdAt)),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _Banner({required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
