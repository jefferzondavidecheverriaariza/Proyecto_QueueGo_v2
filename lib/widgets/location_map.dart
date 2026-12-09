import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class MapPin {
  final double latitude;
  final double longitude;
  final IconData icon;
  final Color color;
  final String label;

  const MapPin({
    required this.latitude,
    required this.longitude,
    required this.icon,
    required this.color,
    required this.label,
  });
}

/// Mapa con OpenStreetMap (sin claves de API) para recogida, entrega y repartidor.
class LocationMap extends StatelessWidget {
  final List<MapPin> pins;
  final double height;
  final double borderRadius;
  final bool allowFullscreen;

  const LocationMap({
    super.key,
    required this.pins,
    this.height = 220,
    this.borderRadius = 16,
    this.allowFullscreen = true,
  });

  void _openFullscreen(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => _FullscreenLocationMap(pins: pins)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (pins.isEmpty) return const SizedBox.shrink();

    final points = [for (final p in pins) LatLng(p.latitude, p.longitude)];

    final camera = points.length == 1
        ? MapOptions(initialCenter: points.first, initialZoom: 15)
        : MapOptions(
            initialCameraFit: CameraFit.coordinates(
              coordinates: points,
              padding: const EdgeInsets.all(48),
              maxZoom: 16,
            ),
          );

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: FlutterMap(
                options: camera,
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.queuego',
                  ),
                  MarkerLayer(
                    markers: [
                      for (final pin in pins)
                        Marker(
                          point: LatLng(pin.latitude, pin.longitude),
                          width: 44,
                          height: 44,
                          child: Tooltip(
                            message: pin.label,
                            child: Icon(pin.icon, color: pin.color, size: 38),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (allowFullscreen)
              Positioned(
                top: 8,
                right: 8,
                child: _MapIconButton(
                  icon: Icons.fullscreen_rounded,
                  tooltip: 'Ver mapa en pantalla completa',
                  onPressed: () => _openFullscreen(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FullscreenLocationMap extends StatelessWidget {
  final List<MapPin> pins;

  const _FullscreenLocationMap({required this.pins});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: LocationMap(
              pins: pins,
              height: MediaQuery.sizeOf(context).height,
              borderRadius: 0,
              allowFullscreen: false,
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: _MapIconButton(
                  icon: Icons.fullscreen_exit_rounded,
                  tooltip: 'Salir de pantalla completa',
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _MapIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.62),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        color: Colors.white,
        icon: Icon(icon),
      ),
    );
  }
}
