import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/utils/formatters.dart';
import '../../models/customer_address.dart';
import '../../models/delivery_service.dart';
import '../../models/payment_method.dart';
import '../../models/service_request.dart';
import '../../patterns/creational/factory_method/service_factory.dart';
import '../../patterns/structural/facade/queuego_facade.dart';
import '../../services/location_service.dart';
import '../../widgets/address_search_field.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/delivery_feedback.dart';
import 'service_tracking_screen.dart';
import '../../widgets/neon/neon_button.dart';

/// Solicitud de un servicio. El tipo de servicio llega ya elegido:
/// NO se vuelve a preguntar.
class RequestServiceScreen extends StatefulWidget {
  final DeliveryService service;
  final String requesterType;
  final ServiceRequest? repeatFrom;

  const RequestServiceScreen({
    super.key,
    required this.service,
    required this.requesterType,
    this.repeatFrom,
  });

  @override
  State<RequestServiceScreen> createState() => _RequestServiceScreenState();
}

Widget _contactNameField({
  required TextEditingController controller,
  required String label,
}) {
  return TextFormField(
    controller: controller,
    textCapitalization: TextCapitalization.words,
    autofillHints: const [AutofillHints.name],
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: const Icon(Icons.person_outline_rounded),
    ),
    validator: (value) => (value ?? '').trim().length < 2
        ? 'Ingresa el nombre de contacto.'
        : null,
  );
}

class _RequestServiceScreenState extends State<RequestServiceScreen> {
  final _facade = ServiceLocator.facade;
  final _formKey = GlobalKey<FormState>();

  final _pickup = TextEditingController();
  final _delivery = TextEditingController();
  final _pickupContactName = TextEditingController();
  final _deliveryContactName = TextEditingController();
  final _pickupNeighborhood = TextEditingController();
  final _deliveryNeighborhood = TextEditingController();
  final _notes = TextEditingController();

  late final ServiceType _type;

  GeoPoint? _pickupPoint;
  GeoPoint? _deliveryPoint;
  String _payment = PaymentKinds.efectivo;

  bool _working = false;

  List<CustomerAddress> _saved = [];

  @override
  void initState() {
    super.initState();
    _type = ServiceTypeFactory.fromService(widget.service);
    _restoreRequest();
    _loadPreferences();
  }

  void _restoreRequest() {
    final request = widget.repeatFrom;
    if (request == null) return;

    _restoreAddress(request.pickupAddress, _pickup, _pickupNeighborhood);
    _restoreAddress(request.deliveryAddress, _delivery, _deliveryNeighborhood);
    _pickupContactName.text = request.pickupContactName ?? '';
    _deliveryContactName.text = request.deliveryContactName ?? '';
    _notes.text = request.notes ?? '';
    _pickupPoint = GeoPoint(request.pickupLatitude, request.pickupLongitude);
    _deliveryPoint = GeoPoint(
      request.deliveryLatitude,
      request.deliveryLongitude,
    );
    if (request.paymentMethod == PaymentKinds.efectivo ||
        request.paymentMethod == PaymentKinds.qr) {
      _payment = request.paymentMethod!;
    }
  }

  void _restoreAddress(
    String value,
    TextEditingController address,
    TextEditingController neighborhood,
  ) {
    const marker = ', Barrio ';
    final separator = value.lastIndexOf(marker);
    if (separator < 0) {
      address.text = value;
      return;
    }

    address.text = value.substring(0, separator);
    neighborhood.text = value.substring(separator + marker.length);
  }

  @override
  void dispose() {
    _pickup.dispose();
    _delivery.dispose();
    _pickupContactName.dispose();
    _deliveryContactName.dispose();
    _pickupNeighborhood.dispose();
    _deliveryNeighborhood.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    try {
      final results = await Future.wait([
        _facade.addresses(),
        _facade.paymentMethods(),
      ]);

      if (!mounted) return;

      final addresses = results[0] as List<CustomerAddress>;
      final methods = results[1] as List<PaymentMethod>;

      setState(() {
        _saved = addresses;

        final defaults = methods.where((m) => m.isDefault);
        final hasPreviousPayment =
            widget.repeatFrom?.paymentMethod == PaymentKinds.efectivo ||
            widget.repeatFrom?.paymentMethod == PaymentKinds.qr;
        if (!hasPreviousPayment && defaults.isNotEmpty) {
          _payment = defaults.first.kind;
        }
      });
    } catch (_) {
      // Son atajos opcionales; el formulario funciona sin ellos.
    }
  }

  Future<void> _chooseSaved({required bool pickup}) async {
    if (_saved.isEmpty) {
      AppFeedback.info(
        context,
        'Aún no tienes direcciones guardadas. Agrégalas desde Perfil.',
      );
      return;
    }

    final selected = await showModalBottomSheet<CustomerAddress>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final a in _saved)
              ListTile(
                leading: Icon(
                  a.isDefault ? Icons.star_rounded : Icons.place_outlined,
                ),
                title: Text(a.label),
                subtitle: Text(a.address),
                onTap: () => Navigator.pop(sheetContext, a),
              ),
          ],
        ),
      ),
    );

    if (selected == null) return;

    setState(() {
      final point = GeoPoint(selected.latitude, selected.longitude);
      if (pickup) {
        _pickup.text = selected.address;
        _pickupNeighborhood.clear();
        _pickupPoint = point;
      } else {
        _delivery.text = selected.address;
        _deliveryNeighborhood.clear();
        _deliveryPoint = point;
      }
    });
  }

  Future<void> _review() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _working = true);

    try {
      // Ubica las direcciones escritas que aún no tienen coordenadas.
      _pickupPoint ??= await _facade.geocode(
        _addressWithNeighborhood(_pickup.text, _pickupNeighborhood.text),
      );
      _deliveryPoint ??= await _facade.geocode(
        _addressWithNeighborhood(_delivery.text, _deliveryNeighborhood.text),
      );

      final quote = _facade.quote(
        service: widget.service,
        pickup: _pickupPoint!,
        delivery: _deliveryPoint!,
      );

      if (!mounted) return;
      setState(() => _working = false);

      final confirmed = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _SummarySheet(
          type: _type,
          pickup: _addressWithNeighborhood(
            _pickup.text,
            _pickupNeighborhood.text,
          ),
          pickupContactName: _pickupContactName.text.trim(),
          delivery: _addressWithNeighborhood(
            _delivery.text,
            _deliveryNeighborhood.text,
          ),
          deliveryContactName: _type.requiresRecipientName
              ? _deliveryContactName.text.trim()
              : null,
          notes: _notes.text.trim(),
          payment: _payment,
          quote: quote,
        ),
      );

      if (confirmed == true) await _submit();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _submit() async {
    setState(() => _working = true);
    final stage = ValueNotifier(RequestSubmissionStage.sending);
    final progressDialog = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RequestProgressDialog(stage: stage),
    );
    var progressDialogOpen = true;

    try {
      final result = await _facade.submitServiceRequest(
        requesterType: widget.requesterType,
        service: widget.service,
        pickupAddress: _addressWithNeighborhood(
          _pickup.text,
          _pickupNeighborhood.text,
        ),
        pickupContactName: _pickupContactName.text.trim(),
        pickup: _pickupPoint!,
        deliveryAddress: _addressWithNeighborhood(
          _delivery.text,
          _deliveryNeighborhood.text,
        ),
        deliveryContactName: _type.requiresRecipientName
            ? _deliveryContactName.text.trim()
            : null,
        delivery: _deliveryPoint!,
        paymentKind: _payment,
        notes: _notes.text,
      );

      stage.value = RequestSubmissionStage.confirmed;
      await Future.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;

      stage.value = result.courierAssigned
          ? RequestSubmissionStage.assigned
          : RequestSubmissionStage.searching;
      await Future.delayed(const Duration(milliseconds: 1000));
      if (!mounted) return;

      Navigator.of(context, rootNavigator: true).pop();
      progressDialogOpen = false;
      await progressDialog;
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ServiceTrackingScreen(requestId: result.requestId),
        ),
      );
    } catch (e) {
      if (mounted) {
        if (progressDialogOpen) {
          Navigator.of(context, rootNavigator: true).pop();
          progressDialogOpen = false;
          await progressDialog;
        }
        if (mounted) AppFeedback.error(context, e);
      }
    } finally {
      stage.dispose();
      if (mounted) setState(() => _working = false);
    }
  }

  String _addressWithNeighborhood(String address, String neighborhood) {
    final trimmedAddress = address.trim();
    final trimmedNeighborhood = neighborhood.trim();
    if (trimmedNeighborhood.isEmpty) return trimmedAddress;
    return '$trimmedAddress, Barrio $trimmedNeighborhood';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(_type.data.name)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(_type.icon, color: theme.colorScheme.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tipo de servicio',
                                style: theme.textTheme.bodySmall,
                              ),
                              Text(
                                _type.data.name,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  AddressSearchField(
                    controller: _pickup,
                    label: _type.pickupLabel,
                    icon: Icons.location_on_outlined,
                    point: _pickupPoint,
                    mapHint: _deliveryPoint,
                    onPointChanged: (p) => setState(() => _pickupPoint = p),
                    onChooseSaved: () => _chooseSaved(pickup: true),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _pickupNeighborhood,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Barrio de recogida (opcional)',
                      prefixIcon: Icon(Icons.location_city_outlined),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _contactNameField(
                    controller: _pickupContactName,
                    label: 'Nombre de quien entrega',
                  ),
                  if (_type.requiresRecipientName) ...[
                    const SizedBox(height: 18),
                    AddressSearchField(
                      controller: _delivery,
                      label: _type.deliveryLabel,
                      icon: Icons.flag_outlined,
                      point: _deliveryPoint,
                      mapHint: _pickupPoint,
                      onPointChanged: (p) => setState(() => _deliveryPoint = p),
                      onChooseSaved: () => _chooseSaved(pickup: false),
                      showMyLocation: false,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _deliveryNeighborhood,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Barrio de entrega (opcional)',
                        prefixIcon: Icon(Icons.location_city_outlined),
                      ),
                    ),
                    const SizedBox(height: 18),
                    _contactNameField(
                      controller: _deliveryContactName,
                      label: 'Nombre de quien recibe',
                    ),
                  ],
                  if (!_type.requiresRecipientName) ...[
                    AddressSearchField(
                      controller: _delivery,
                      label: _type.deliveryLabel,
                      icon: Icons.flag_outlined,
                      point: _deliveryPoint,
                      mapHint: _pickupPoint,
                      onPointChanged: (p) => setState(() => _deliveryPoint = p),
                      onChooseSaved: () => _chooseSaved(pickup: false),
                      showMyLocation: false,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _deliveryNeighborhood,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Barrio de entrega (opcional)',
                        prefixIcon: Icon(Icons.location_city_outlined),
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                  TextFormField(
                    controller: _notes,
                    maxLines: 3,
                    maxLength: 300,
                    decoration: InputDecoration(
                      labelText: 'Información adicional (opcional)',
                      hintText: _type.notesHint,
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Método de pago',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: PaymentKinds.efectivo,
                        icon: Icon(Icons.payments_outlined),
                        label: Text('Efectivo'),
                      ),
                      ButtonSegment(
                        value: PaymentKinds.qr,
                        icon: Icon(Icons.qr_code_2_rounded),
                        label: Text('QR'),
                      ),
                    ],
                    selected: {_payment},
                    onSelectionChanged: (value) =>
                        setState(() => _payment = value.first),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _payment == PaymentKinds.qr
                        ? 'El repartidor te mostrará su QR para pagar. '
                              'QueueGo registra el pago como reportado hasta verificarlo.'
                        : 'Pagas en efectivo al repartidor.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  NeonButton(
                    onPressed: _working ? null : _review,
                    child: _working
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : const Text('Revisar resumen'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummarySheet extends StatelessWidget {
  final ServiceType type;
  final String pickup;
  final String pickupContactName;
  final String delivery;
  final String? deliveryContactName;
  final String notes;
  final String payment;
  final QuotePreview quote;

  const _SummarySheet({
    required this.type,
    required this.pickup,
    required this.pickupContactName,
    required this.delivery,
    this.deliveryContactName,
    required this.notes,
    required this.payment,
    required this.quote,
  });

  Widget _row(BuildContext context, String label, String value) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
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

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Resumen del servicio',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            _row(context, 'Servicio', type.data.name),
            _row(context, 'Recogida', pickup),
            _row(context, 'Quien entrega', pickupContactName),
            _row(context, 'Entrega', delivery),
            if (deliveryContactName != null)
              _row(context, 'Recibe', deliveryContactName!),
            _row(context, 'Distancia', Formatters.km(quote.distanceKm)),
            _row(
              context,
              'Tiempo estimado',
              Formatters.minutes(quote.estimatedMinutes),
            ),
            if (notes.isNotEmpty) _row(context, 'Información', notes),
            _row(context, 'Pago', PaymentKinds.label(payment)),
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Valor estimado',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Text(
                  Formatters.cop(quote.quote.amount),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${quote.quote.breakdown}. El valor final lo confirma QueueGo '
              'al crear el servicio.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            NeonButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirmar y solicitar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Volver y editar'),
            ),
          ],
        ),
      ),
    );
  }
}
