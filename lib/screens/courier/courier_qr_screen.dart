import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../models/courier_dashboard.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/neon_button.dart';

/// QR de pago del repartidor (Nequi, Daviplata, Bancolombia u otro).
/// El archivo se guarda en un bucket PRIVADO.
class CourierQrScreen extends StatefulWidget {
  final ValueNotifier<CourierDashboardData?> data;

  const CourierQrScreen({super.key, required this.data});

  @override
  State<CourierQrScreen> createState() => _CourierQrScreenState();
}

class _CourierQrScreenState extends State<CourierQrScreen> {
  final _courier = ServiceLocator.courier;
  final _reference = TextEditingController();

  late String _provider;
  Uint8List? _newImage;
  String _contentType = 'image/jpeg';
  String? _currentUrl;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final data = widget.data.value;

    _provider = QrProviders.all.contains(data?.qrProvider)
        ? data!.qrProvider!
        : QrProviders.all.first;
    _reference.text = data?.qrReference ?? '';

    _loadCurrent();
  }

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  Future<void> _loadCurrent() async {
    final path = widget.data.value?.qrImagePath;
    if (path == null) return;

    try {
      final url =
          await _courier.privateImageUrl(StorageBuckets.courierQr, path);
      if (mounted) setState(() => _currentUrl = url);
    } catch (_) {
      // Si no se puede mostrar, se podrá reemplazar.
    }
  }

  Future<void> _pick() async {
    final source = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tomar foto del QR'),
              onTap: () => Navigator.pop(sheetContext, true),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(sheetContext, false),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    try {
      final image = await _courier.pickQrImage(fromCamera: source);
      if (image != null && mounted) {
        setState(() {
          _newImage = image.bytes;
          _contentType = image.contentType;
        });
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);

    try {
      await _courier.saveQr(
        image: _newImage,
        contentType: _contentType,
        provider: _provider,
        reference: _reference.text,
        currentPath: widget.data.value?.qrImagePath,
      );

      widget.data.value = await _courier.dashboard();

      if (!mounted) return;
      AppFeedback.success(context, 'QR guardado.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Mi QR de pago')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 260,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: _newImage != null
                        ? Image.memory(_newImage!, fit: BoxFit.contain)
                        : _currentUrl != null
                            ? Image.network(_currentUrl!, fit: BoxFit.contain)
                            : const Center(
                                child: Icon(Icons.qr_code_2_rounded, size: 72),
                              ),
                  ),
                  const SizedBox(height: 10),
                  NeonButton.icon(
        outlined: true,
                    onPressed: _saving ? null : _pick,
                    icon: const Icon(Icons.upload_outlined),
                    label: Text(
                      _newImage == null && _currentUrl == null
                          ? 'Agregar imagen del QR'
                          : 'Cambiar imagen',
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _provider,
                    decoration:
                        const InputDecoration(labelText: 'Billetera o banco'),
                    items: [
                      for (final p in QrProviders.all)
                        DropdownMenuItem(value: p, child: Text(p)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _provider = v);
                    },
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _reference,
                    decoration: const InputDecoration(
                      labelText: 'Referencia (opcional)',
                      helperText: 'Ej: número o llave de tu cuenta',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Escanear tu QR no confirma el pago por sí solo: tú debes verificar que lo recibiste.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  NeonButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : const Text('Guardar QR'),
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
