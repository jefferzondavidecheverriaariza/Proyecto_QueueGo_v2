import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/di/service_locator.dart';
import '../../core/theme/neon_palette.dart';
import '../../services/location_service.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/glass_card.dart';
import '../../widgets/neon/neon_button.dart';

class MapPickResult {
  final GeoPoint point;
  final String address;

  const MapPickResult({required this.point, required this.address});
}

/// Mapa para ubicar una dirección: el pin queda fijo al centro y se mueve el
/// mapa; abajo se muestra la dirección del punto elegido.
class MapPickerScreen extends StatefulWidget {
  final GeoPoint initial;
  final String title;

  const MapPickerScreen({
    super.key,
    required this.initial,
    required this.title,
  });

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  final _facade = ServiceLocator.facade;
  final _map = MapController();

  late LatLng _center;
  String? _address;
  bool _resolving = false;
  bool _locating = false;

  Timer? _debounce;
  int _sequence = 0;

  @override
  void initState() {
    super.initState();
    _center = LatLng(widget.initial.latitude, widget.initial.longitude);
    _resolve();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _map.dispose();
    super.dispose();
  }

  void _scheduleResolve() {
    _debounce?.cancel();
    setState(() => _resolving = true);
    _debounce = Timer(const Duration(milliseconds: 550), _resolve);
  }

  Future<void> _resolve() async {
    final sequence = ++_sequence;

    if (mounted) setState(() => _resolving = true);

    final address = await _facade.describeLocation(
      GeoPoint(_center.latitude, _center.longitude),
    );

    if (!mounted || sequence != _sequence) return;

    setState(() {
      _address = address;
      _resolving = false;
    });
  }

  Future<void> _goToMe() async {
    setState(() => _locating = true);

    try {
      final point = await _facade.currentLocation();
      _center = LatLng(point.latitude, point.longitude);
      _map.move(_center, 17);
      await _resolve();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _confirm() {
    Navigator.pop(
      context,
      MapPickResult(
        point: GeoPoint(_center.latitude, _center.longitude),
        address: _address ?? 'Ubicación seleccionada',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: 16.5,
              onPositionChanged: (camera, hasGesture) {
                _center = camera.center;
                if (hasGesture) _scheduleResolve();
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.queuego',
              ),
            ],
          ),
          // Pin fijo: la punta queda justo en el centro del mapa.
          IgnorePointer(
            child: Center(
              child: Transform.translate(
                offset: const Offset(0, -24),
                child: Icon(
                  Icons.location_on_rounded,
                  size: 52,
                  color: Neon.pink,
                  shadows: [
                    Shadow(
                      color: Neon.pink.withValues(alpha: 0.7),
                      blurRadius: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 190,
            child: FloatingActionButton.small(
              heroTag: 'map_picker_me',
              onPressed: _locating ? null : _goToMe,
              child: _locating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: SafeArea(
              child: GlassCard(
                radius: 22,
                padding: const EdgeInsets.all(16),
                gradient: LinearGradient(
                  colors: [
                    Neon.surfaceDark.withValues(alpha: 0.96),
                    Neon.bgDark2.withValues(alpha: 0.96),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dirección seleccionada',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _resolving
                                ? 'Buscando dirección...'
                                : (_address ?? 'Mueve el mapa para elegir'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (_resolving)
                          const Padding(
                            padding: EdgeInsets.only(left: 10),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    NeonButton(
                      onPressed: _resolving ? null : _confirm,
                      child: const Text('Confirmar ubicación'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
