import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/utils/validators.dart';
import '../../models/business_profile.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/neon_button.dart';

/// Información del negocio y edición del logo.
class BusinessInfoScreen extends StatefulWidget {
  const BusinessInfoScreen({super.key});

  @override
  State<BusinessInfoScreen> createState() => _BusinessInfoScreenState();
}

class _BusinessInfoScreenState extends State<BusinessInfoScreen> {
  final _business = ServiceLocator.business;
  final _formKey = GlobalKey<FormState>();

  final _commercial = TextEditingController();
  final _legal = TextEditingController();
  final _nit = TextEditingController();
  final _address = TextEditingController();
  final _description = TextEditingController();

  BusinessProfile? _profile;
  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _commercial.dispose();
    _legal.dispose();
    _nit.dispose();
    _address.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final profile = await _business.mine();
      if (!mounted) return;

      setState(() {
        _profile = profile;
        _commercial.text = profile?.commercialName ?? '';
        _legal.text = profile?.legalName ?? '';
        _nit.text = profile?.nit ?? '';
        _address.text = profile?.address ?? '';
        _description.text = profile?.description ?? '';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      AppFeedback.error(context, e);
    }
  }

  Future<void> _changeLogo() async {
    final source = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tomar foto'),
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

    setState(() => _uploading = true);

    try {
      final image = await _business.pickLogo(fromCamera: source);
      if (image == null) return;

      await _business.changeLogo(image.bytes, image.contentType);
      await _load();

      if (mounted) AppFeedback.success(context, 'Logo actualizado.');
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      await _business.update(
        legalName: _legal.text.trim().isEmpty ? _commercial.text : _legal.text,
        commercialName: _commercial.text,
        nit: _nit.text,
        address: _address.text,
        description: _description.text,
      );

      if (!mounted) return;
      AppFeedback.success(context, 'Datos del negocio actualizados.');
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
    final logo = _profile?.logoUrl;

    return Scaffold(
      appBar: AppBar(title: const Text('Datos del negocio')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Stack(
                              children: [
                                CircleAvatar(
                                  radius: 52,
                                  backgroundImage:
                                      logo != null && logo.isNotEmpty
                                          ? NetworkImage(logo)
                                          : null,
                                  child: logo == null || logo.isEmpty
                                      ? const Icon(Icons.storefront_outlined,
                                          size: 44)
                                      : null,
                                ),
                                if (_uploading)
                                  const Positioned.fill(
                                    child: CircularProgressIndicator(),
                                  ),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Material(
                                    color: theme.colorScheme.primary,
                                    shape: const CircleBorder(),
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: _uploading ? null : _changeLogo,
                                      child: const Padding(
                                        padding: EdgeInsets.all(8),
                                        child: Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Text(
                              Verification.label(
                                _profile?.verificationStatus ?? '',
                              ),
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: _commercial,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Nombre del negocio',
                            ),
                            validator: (v) =>
                                Validators.required(v, 'El nombre'),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _legal,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Razón social',
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _nit,
                            decoration:
                                const InputDecoration(labelText: 'NIT'),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _address,
                            decoration: const InputDecoration(
                              labelText: 'Dirección',
                            ),
                            validator: (v) =>
                                Validators.required(v, 'La dirección'),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _description,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Descripción',
                              alignLabelWithHint: true,
                            ),
                          ),
                          const SizedBox(height: 24),
                          NeonButton(
                            onPressed: _saving ? null : _save,
                            child: _saving
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : const Text('Guardar cambios'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
