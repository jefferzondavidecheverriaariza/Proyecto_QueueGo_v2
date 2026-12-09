import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/theme/neon_palette.dart';
import '../../core/utils/formatters.dart';
import '../../models/courier_dashboard.dart';
import '../../models/profile.dart';
import '../../patterns/creational/abstract_factory/menu_factory.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/glass_card.dart';
import '../../widgets/neon/neon_button.dart';
import '../../widgets/neon/stat_pill.dart';
import '../../widgets/queuego_logo.dart';
import 'courier_pass_screen.dart';

class CourierHomeTab extends StatefulWidget {
  final ValueNotifier<Profile?> profile;
  final ValueNotifier<CourierDashboardData?> data;
  final ValueNotifier<int> refresh;
  final RoleWelcome Function(String firstName) welcome;
  final VoidCallback onChanged;
  final VoidCallback onOpenServices;
  final VoidCallback onOpenHistory;

  const CourierHomeTab({
    super.key,
    required this.profile,
    required this.data,
    required this.refresh,
    required this.welcome,
    required this.onChanged,
    required this.onOpenServices,
    required this.onOpenHistory,
  });

  @override
  State<CourierHomeTab> createState() => _CourierHomeTabState();
}

class _CourierHomeTabState extends State<CourierHomeTab> {
  final _courier = ServiceLocator.courier;

  bool _switching = false;

  Future<void> _toggle(bool value) async {
    setState(() => _switching = true);

    try {
      await _courier.setAvailability(value);
      widget.onChanged();

      if (mounted) {
        AppFeedback.info(
          context,
          value
              ? 'Estás disponible. Compartimos tu ubicación para asignarte servicios.'
              : 'Ya no recibirás servicios nuevos.',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  Future<void> _openPass() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CourierPassScreen(data: widget.data)),
    );
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () async => widget.onChanged(),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight - 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Hero(profile: widget.profile, welcome: widget.welcome),
                const SizedBox(height: 14),
                ValueListenableBuilder<CourierDashboardData?>(
                  valueListenable: widget.data,
                  builder: (context, data, _) {
                    if (data == null) {
                      return const Padding(
                        padding: EdgeInsets.only(top: 50),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    final canToggle = data.canReceiveServices || data.available;
                    final on = data.available;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Disponibilidad: brilla en verde cuando estás activo
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 350),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: on
                                ? [
                                    BoxShadow(
                                      color: Neon.lime.withValues(alpha: 0.45),
                                      blurRadius: 28,
                                    ),
                                  ]
                                : null,
                          ),
                          child: GlassCard(
                            radius: 22,
                            gradient: on
                                ? LinearGradient(
                                    colors: [
                                      Neon.lime.withValues(alpha: 0.28),
                                      Neon.cyan.withValues(alpha: 0.12),
                                    ],
                                  )
                                : null,
                            child: Row(
                              children: [
                                Icon(
                                  on
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_unchecked,
                                  color: on ? Neon.lime : null,
                                  size: 30,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        on ? 'Disponible' : 'No disponible',
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w900,
                                            ),
                                      ),
                                      Text(
                                        !data.isApproved
                                            ? 'Tu cuenta aún no está aprobada.'
                                            : !data.passPaid && !on
                                            ? 'Necesitas el pase de hoy pagado.'
                                            : on
                                            ? 'Te asignamos servicios automáticamente.'
                                            : 'Actívate para recibir servicios.',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: on,
                                  onChanged: (_switching || !canToggle)
                                      ? null
                                      : _toggle,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        GlassCard(
                          radius: 22,
                          child: Row(
                            children: [
                              Icon(
                                data.passPaid
                                    ? Icons.verified_rounded
                                    : Icons.confirmation_number_outlined,
                                color: data.passPaid ? Neon.lime : Neon.amber,
                                size: 28,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Pase diario',
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w900,
                                          ),
                                    ),
                                    Text(
                                      data.passPaid
                                          ? 'Pagado · vence a las 8:00 a. m.'
                                          : data.passReported
                                          ? 'Pago reportado · en verificación'
                                          : 'Pendiente · ${Formatters.cop(data.passAmount)}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              if (!data.passPaid)
                                NeonButton.compact(
                                  onPressed: _openPass,
                                  child: const Text('Pagar'),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        GlassCard(
                          radius: 22,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                color: Neon.amber,
                                size: 30,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      data.rating == null
                                          ? 'Sin calificaciones todavía'
                                          : 'Promedio ${data.rating!.toStringAsFixed(1)} de 5',
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w900,
                                          ),
                                    ),
                                    Text(
                                      '${data.ratingCount} '
                                      '${data.ratingCount == 1 ? 'calificación' : 'calificaciones'}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: StatPill(
                                icon: Icons.local_shipping_outlined,
                                value: '${data.activeServices}',
                                label: 'Activos',
                                color: Neon.violet,
                                onTap: widget.onOpenServices,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: StatPill(
                                icon: Icons.check_circle_outline,
                                value: '${data.completedToday}',
                                label: 'Completados hoy',
                                color: Neon.lime,
                                onTap: widget.onOpenHistory,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: StatPill(
                                icon: Icons.payments_outlined,
                                value: Formatters.cop(data.earningsToday),
                                label: 'Valor de hoy',
                                color: Neon.cyan,
                                onTap: widget.onOpenHistory,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.gps_fixed_rounded,
                              size: 14,
                              color: on ? Neon.lime : theme.colorScheme.outline,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              on
                                  ? 'GPS activo mientras la app esté abierta'
                                  : 'El GPS solo se usa mientras estás disponible',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.outline,
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final ValueNotifier<Profile?> profile;
  final RoleWelcome Function(String firstName) welcome;

  const _Hero({required this.profile, required this.welcome});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          colors: [
            Neon.cyan.withValues(alpha: 0.40),
            Neon.violet.withValues(alpha: 0.45),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
            color: Neon.cyan.withValues(alpha: 0.22),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: ValueListenableBuilder<Profile?>(
              valueListenable: profile,
              builder: (context, p, _) {
                final copy = welcome(p?.firstName ?? 'Repartidor');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const QueueGoLogo(height: 30),
                    const SizedBox(height: 12),
                    Text(
                      copy.title,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      copy.subtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          ValueListenableBuilder<Profile?>(
            valueListenable: profile,
            builder: (context, p, _) {
              final url = p?.avatarUrl;
              return Container(
                padding: const EdgeInsets.all(2.5),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(colors: Neon.ring),
                ),
                child: CircleAvatar(
                  radius: 28,
                  backgroundImage: url != null && url.isNotEmpty
                      ? NetworkImage(url)
                      : null,
                  child: url == null || url.isEmpty
                      ? const Icon(Icons.two_wheeler_rounded, size: 28)
                      : null,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
