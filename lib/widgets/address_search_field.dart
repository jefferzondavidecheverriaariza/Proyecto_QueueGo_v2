import 'dart:async';

import 'package:flutter/material.dart';

import '../core/constants/app_constants.dart';
import '../core/di/service_locator.dart';
import '../core/theme/neon_palette.dart';
import '../models/place_suggestion.dart';
import '../screens/client/map_picker_screen.dart';
import '../services/location_service.dart';
import 'app_feedback.dart';
import 'neon/neon_button.dart';

/// Campo de dirección tipo Rappi: sugerencias mientras escribes, botón
/// "Mi ubicación" (escribe la dirección, no coordenadas) y "Ubicar en mapa".
class AddressSearchField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;

  /// Coordenadas ya conocidas de lo que está escrito (null = aún sin ubicar).
  final GeoPoint? point;
  final ValueChanged<GeoPoint?> onPointChanged;

  /// Centro inicial del mapa cuando todavía no hay punto.
  final GeoPoint? mapHint;

  /// Si se pasa, aparece el botón de "Mis direcciones".
  final VoidCallback? onChooseSaved;

  /// El botón "Mi ubicación" solo tiene sentido en la dirección de recogida.
  final bool showMyLocation;

  const AddressSearchField({
    super.key,
    required this.controller,
    required this.label,
    required this.point,
    required this.onPointChanged,
    this.icon = Icons.place_outlined,
    this.mapHint,
    this.onChooseSaved,
    this.showMyLocation = true,
  });

  @override
  State<AddressSearchField> createState() => _AddressSearchFieldState();
}

class _AddressSearchFieldState extends State<AddressSearchField> {
  final _facade = ServiceLocator.facade;
  final _focus = FocusNode();

  Timer? _debounce;
  int _sequence = 0;

  List<PlaceSuggestion> _suggestions = [];
  bool _searching = false;
  bool _searched = false;
  bool _failed = false;
  bool _locating = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _clearSuggestions() {
    _sequence++;
    _debounce?.cancel();
    _suggestions = [];
    _searching = false;
    _searched = false;
    _failed = false;
  }

  void _onChanged(String text) {
    setState(() {}); // refresca el botón de borrar

    // Si el usuario edita el texto, la ubicación anterior ya no es válida.
    if (widget.point != null) widget.onPointChanged(null);

    _debounce?.cancel();

    if (text.trim().length < 3) {
      setState(_clearSuggestions);
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 600), () => _search(text));
  }

  Future<void> _search(String text) async {
    final sequence = ++_sequence;

    setState(() {
      _searching = true;
      _failed = false;
    });

    try {
      final results = await _facade.searchPlaces(text, near: widget.mapHint);

      // Se ignora si el usuario ya escribió otra cosa.
      if (!mounted || sequence != _sequence) return;

      setState(() {
        _suggestions = results;
        _searching = false;
        _searched = true;
      });
    } catch (_) {
      if (!mounted || sequence != _sequence) return;

      setState(() {
        _suggestions = [];
        _searching = false;
        _searched = true;
        _failed = true;
      });
    }
  }

  void _select(PlaceSuggestion suggestion) {
    widget.controller.text = suggestion.label;
    widget.controller.selection = TextSelection.collapsed(
      offset: widget.controller.text.length,
    );

    setState(_clearSuggestions);
    _focus.unfocus();

    widget.onPointChanged(
      GeoPoint(suggestion.latitude, suggestion.longitude),
    );
  }

  void _clearAll() {
    widget.controller.clear();
    widget.onPointChanged(null);
    setState(_clearSuggestions);
  }

  Future<void> _useMyLocation() async {
    setState(() => _locating = true);

    try {
      final point = await _facade.currentLocation();
      final address = await _facade.describeLocation(point);

      if (!mounted) return;

      widget.controller.text = address;
      setState(_clearSuggestions);
      _focus.unfocus();
      widget.onPointChanged(point);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _openMap() async {
    _focus.unfocus();

    final start = widget.point ??
        widget.mapHint ??
        const GeoPoint(
          AppConstants.defaultLatitude,
          AppConstants.defaultLongitude,
        );

    final result = await Navigator.push<MapPickResult>(
      context,
      MaterialPageRoute(
        builder: (_) => MapPickerScreen(initial: start, title: widget.label),
      ),
    );

    if (result == null || !mounted) return;

    widget.controller.text = result.address;
    setState(_clearSuggestions);
    widget.onPointChanged(result.point);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final located = widget.point != null;
    final hasText = widget.controller.text.isNotEmpty;
    final dark = Neon.isDark(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: widget.controller,
          focusNode: _focus,
          textInputAction: TextInputAction.search,
          textCapitalization: TextCapitalization.sentences,
          onChanged: _onChanged,
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: 'Escribe la dirección o el lugar',
            prefixIcon: Icon(
              located ? Icons.check_circle_rounded : widget.icon,
              color: located ? Neon.lime : null,
            ),
            suffixIcon: hasText
                ? IconButton(
                    tooltip: 'Borrar',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: _clearAll,
                  )
                : null,
          ),
          validator: (v) => (v == null || v.trim().length < 5)
              ? 'Escribe una dirección válida.'
              : null,
        ),
        if (_searching || _suggestions.isNotEmpty || (_searched && hasText))
          Container(
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              color: dark ? Neon.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: dark
                    ? Colors.white.withValues(alpha: 0.12)
                    : theme.colorScheme.outlineVariant,
              ),
              boxShadow: [
                BoxShadow(
                  color: Neon.violet.withValues(alpha: 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Column(
                children: [
                  if (_searching)
                    const LinearProgressIndicator(minHeight: 2),
                  for (final s in _suggestions)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.place_outlined, size: 22),
                      title: Text(
                        s.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: s.subtitle == null
                          ? null
                          : Text(
                              s.subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                      onTap: () => _select(s),
                    ),
                  if (!_searching && _suggestions.isEmpty && _searched)
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        _failed
                            ? 'No pudimos cargar sugerencias. Escribe la dirección completa o ubícala en el mapa.'
                            : 'Sin resultados. Prueba con otro nombre o ubícala en el mapa.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            if (widget.showMyLocation) ...[
              Expanded(
                child: NeonButton.compactIcon(
                  outlined: true,
                  onPressed: _locating ? null : _useMyLocation,
                  icon: _locating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_rounded),
                  label: const Text('Mi ubicación'),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: NeonButton.compactIcon(
                outlined: true,
                onPressed: _openMap,
                icon: const Icon(Icons.map_outlined),
                label: Text(
                  widget.showMyLocation ? 'En el mapa' : 'Ubicar en el mapa',
                ),
              ),
            ),
            if (widget.onChooseSaved != null) ...[
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Mis direcciones',
                onPressed: widget.onChooseSaved,
                icon: const Icon(Icons.bookmark_border_rounded),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
