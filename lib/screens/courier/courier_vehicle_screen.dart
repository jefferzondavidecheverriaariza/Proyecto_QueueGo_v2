import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/utils/validators.dart';
import '../../models/courier_dashboard.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/neon_button.dart';

class CourierVehicleScreen extends StatefulWidget {
  final ValueNotifier<CourierDashboardData?> data;

  const CourierVehicleScreen({super.key, required this.data});

  @override
  State<CourierVehicleScreen> createState() => _CourierVehicleScreenState();
}

class _CourierVehicleScreenState extends State<CourierVehicleScreen> {
  final _courier = ServiceLocator.courier;
  final _formKey = GlobalKey<FormState>();
  final _plate = TextEditingController();

  late String _type;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final current = widget.data.value?.vehicleType;
    _type = VehicleTypes.all.contains(current) ? current! : VehicleTypes.all.first;
    _plate.text = widget.data.value?.vehiclePlate ?? '';
  }

  @override
  void dispose() {
    _plate.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      await _courier.updateVehicle(
        vehicleType: _type,
        vehiclePlate: _plate.text,
      );
      widget.data.value = await _courier.dashboard();

      if (!mounted) return;
      AppFeedback.success(context, 'Vehículo actualizado.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mi vehículo')),
      body: SafeArea(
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
                    DropdownButtonFormField<String>(
                      initialValue: _type,
                      decoration: const InputDecoration(
                        labelText: 'Tipo de vehículo',
                      ),
                      items: [
                        for (final v in VehicleTypes.all)
                          DropdownMenuItem(value: v, child: Text(v)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _type = v);
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _plate,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(labelText: 'Placa'),
                      validator: (v) => Validators.required(v, 'La placa'),
                    ),
                    const SizedBox(height: 24),
                    NeonButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5),
                            )
                          : const Text('Guardar'),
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
