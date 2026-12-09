import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/theme/neon_palette.dart';
import '../../core/utils/formatters.dart';
import '../../models/delivery_service.dart';
import '../../models/profile.dart';
import '../../models/service_request.dart';
import '../../patterns/behavioral/observer/order_observer.dart';
import '../../patterns/creational/abstract_factory/menu_factory.dart';
import '../../patterns/creational/factory_method/service_factory.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/action_tile.dart';
import '../../widgets/neon/glass_card.dart';
import '../../widgets/neon/neon_button.dart';
import '../../widgets/neon/stat_pill.dart';
import '../../widgets/queuego_logo.dart';
import '../../widgets/request_tile.dart';
import 'notifications_screen.dart';
import 'request_service_screen.dart';
import 'service_tracking_screen.dart';

/// Inicio del cliente / negocio: encabezado, resumen del mes, atajos y
/// actividad reciente en un carrusel (sin listas largas).
class ClientHomeTab extends StatefulWidget {
  final ValueNotifier<Profile?> profile;
  final ValueNotifier<int> unread;
  final ValueNotifier<int> refresh;
  final RoleWelcome Function(String firstName) welcome;
  final VoidCallback onUnreadChanged;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenServices;
  final VoidCallback onChanged;

  /// Lleva a la pestaña Actividad (botón "Ver todo").
  final VoidCallback? onOpenActivity;

  /// 'cliente' o 'negocio'.
  final String requesterType;

  /// Los negocios ven además el gasto mensual.
  final bool showSpend;

  const ClientHomeTab({
    super.key,
    this.requesterType = Roles.cliente,
    this.showSpend = false,
    required this.profile,
    required this.unread,
    required this.refresh,
    required this.welcome,
    required this.onUnreadChanged,
    required this.onOpenProfile,
    required this.onOpenServices,
    required this.onChanged,
    this.onOpenActivity,
  });

  @override
  State<ClientHomeTab> createState() => _ClientHomeTabState();
}

class _ClientHomeTabState extends State<ClientHomeTab> {
  final _facade = ServiceLocator.facade;

  final ServiceStatusSubject _subject = ServiceStatusSubject();
  late final ServiceStatusWatcher _watcher;

  List<ServiceRequest> _requests = [];
  List<DeliveryService> _catalog = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();

    // OBSERVER: reacciona a los cambios de estado del servicio activo.
    _subject.attach(CallbackStatusObserver((_) => _load(silent: true)));
    _subject.attach(
      InAppNotificationObserver((message) {
        if (mounted) AppFeedback.info(context, message);
        widget.onUnreadChanged();
      }),
    );

    _watcher = ServiceStatusWatcher(
      subject: _subject,
      fetchStatus: _facade.requestStatus,
    );

    widget.refresh.addListener(_onRefresh);
    _load();
  }

  @override
  void dispose() {
    widget.refresh.removeListener(_onRefresh);
    _watcher.stop();
    super.dispose();
  }

  void _onRefresh() => _load(silent: true);

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) setState(() => _loading = true);

    try {
      final results = await Future.wait([
        _facade.myRequests(),
        _facade.catalog(),
      ]);

      if (!mounted) return;

      final requests = results[0] as List<ServiceRequest>;
      final catalog = results[1] as List<DeliveryService>;

      setState(() {
        _requests = requests;
        _catalog = catalog;
        _loading = false;
        _failed = false;
      });

      final active = requests.where((r) => r.isActive).toList();
      if (active.isEmpty) {
        _watcher.stop();
      } else {
        _watcher.start(active.first.id);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  List<DeliveryService> get _frequentServices {
    final counts = <String, int>{};
    for (final r in _requests) {
      counts[r.deliveryServiceId] = (counts[r.deliveryServiceId] ?? 0) + 1;
    }

    final ids = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));

    final result = <DeliveryService>[];
    for (final id in ids) {
      final match = _catalog.where((s) => s.id == id);
      if (match.isNotEmpty) result.add(match.first);
      if (result.length == 3) break;
    }
    return result;
  }

  List<ServiceRequest> get _thisMonth {
    final now = DateTime.now();
    return _requests.where((r) {
      final d = r.createdAt.toLocal();
      return d.year == now.year && d.month == now.month;
    }).toList();
  }

  Future<void> _openRequest(DeliveryService service) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RequestServiceScreen(
          service: service,
          requesterType: widget.requesterType,
        ),
      ),
    );
    widget.onChanged();
  }

  Future<void> _openTracking(ServiceRequest request) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ServiceTrackingScreen(requestId: request.id),
      ),
    );
    widget.onChanged();
  }

  Future<void> _openNotifications() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    );
    widget.onUnreadChanged();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 18,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Hero(
                    profile: widget.profile,
                    unread: widget.unread,
                    welcome: widget.welcome,
                    spend: widget.showSpend ? _spendThisMonth() : null,
                    onNotifications: _openNotifications,
                    onProfile: widget.onOpenProfile,
                  ),
                  const SizedBox(height: 14),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.only(top: 50),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_failed)
                    _ErrorBox(onRetry: _load)
                  else
                    ..._content(context),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  double _spendThisMonth() => _thisMonth
      .where((r) => !r.isCancelled)
      .fold<double>(0, (sum, r) => sum + r.servicePrice);

  List<Widget> _content(BuildContext context) {
    final theme = Theme.of(context);
    final month = _thisMonth;
    final frequent = _frequentServices;
    final hasHistory = _requests.isNotEmpty;

    return [
      _Title(widget.showSpend ? 'Domicilios este mes' : 'Servicios del mes'),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: StatPill(
              icon: Icons.local_shipping_outlined,
              value: '${month.length}',
              label: 'Realizados',
              color: Neon.violet,
              onTap: widget.onOpenActivity,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: StatPill(
              icon: Icons.timelapse_rounded,
              value: '${month.where((r) => r.isActive).length}',
              label: 'En curso',
              color: Neon.amber,
              onTap: widget.onOpenActivity,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: StatPill(
              icon: Icons.check_circle_outline,
              value: '${month.where((r) => r.isCompleted).length}',
              label: 'Completados',
              color: Neon.lime,
              onTap: widget.onOpenActivity,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: StatPill(
              icon: Icons.cancel_outlined,
              value: '${month.where((r) => r.isCancelled).length}',
              label: 'Cancelados',
              color: Neon.pink,
              onTap: widget.onOpenActivity,
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      if (hasHistory && frequent.isNotEmpty) ...[
        const _Title('Servicios frecuentes'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var i = 0; i < frequent.length; i++)
              SizedBox(
                width: 150,
                height: 112,
                child: Builder(
                  builder: (context) {
                    final type = ServiceTypeFactory.fromService(frequent[i]);
                    return ActionTile(
                      compact: true,
                      icon: type.icon,
                      title: type.data.name,
                      color: const [Neon.violet, Neon.cyan, Neon.pink][i % 3],
                      onTap: () => _openRequest(frequent[i]),
                    );
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
      ] else if (!hasHistory) ...[
        GlassCard(
          gradient: LinearGradient(
            colors: [
              Neon.violet.withValues(alpha: 0.30),
              Neon.cyan.withValues(alpha: 0.12),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          child: Row(
            children: [
              const Icon(Icons.rocket_launch_rounded, size: 40),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pide tu primer servicio',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Nosotros asignamos al repartidor.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    NeonButton.compact(
                      onPressed: widget.onOpenServices,
                      child: const Text('Ver servicios'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
      if (hasHistory) ...[
        Row(
          children: [
            const Expanded(child: _Title('Actividad reciente')),
            if (widget.onOpenActivity != null)
              TextButton(
                onPressed: widget.onOpenActivity,
                style: TextButton.styleFrom(
                  foregroundColor: Neon.pink,
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(
                  'Ver todo (${_requests.length})',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (final request in _requests.take(frequent.isNotEmpty ? 2 : 3))
          RequestTile(request: request, onTap: () => _openTracking(request)),
      ],
    ];
  }
}

class _Hero extends StatelessWidget {
  final ValueNotifier<Profile?> profile;
  final ValueNotifier<int> unread;
  final RoleWelcome Function(String firstName) welcome;
  final double? spend;
  final VoidCallback onNotifications;
  final VoidCallback onProfile;

  const _Hero({
    required this.profile,
    required this.unread,
    required this.welcome,
    required this.spend,
    required this.onNotifications,
    required this.onProfile,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          colors: [
            Neon.violet.withValues(alpha: 0.55),
            Neon.cyan.withValues(alpha: 0.18),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
            color: Neon.violet.withValues(alpha: 0.30),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const QueueGoLogo(height: 32),
              const SizedBox(width: 8),
              Text(
                'QueueGo',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              ValueListenableBuilder<int>(
                valueListenable: unread,
                builder: (context, count, _) => IconButton(
                  tooltip: 'Notificaciones',
                  onPressed: onNotifications,
                  icon: Badge(
                    isLabelVisible: count > 0,
                    label: Text(count > 9 ? '9+' : '$count'),
                    child: const Icon(Icons.notifications_outlined),
                  ),
                ),
              ),
              ValueListenableBuilder<Profile?>(
                valueListenable: profile,
                builder: (context, p, _) {
                  final url = p?.avatarUrl;
                  return GestureDetector(
                    onTap: onProfile,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(colors: Neon.ring),
                      ),
                      child: CircleAvatar(
                        radius: 17,
                        backgroundImage: url != null && url.isNotEmpty
                            ? NetworkImage(url)
                            : null,
                        child: url == null || url.isEmpty
                            ? const Icon(Icons.person_outline, size: 19)
                            : null,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          ValueListenableBuilder<Profile?>(
            valueListenable: profile,
            builder: (context, p, _) {
              final copy = welcome(p?.firstName ?? 'Cliente');
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    copy.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    copy.subtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              );
            },
          ),
          if (spend != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.payments_outlined, size: 20),
                  const SizedBox(width: 10),
                  const Text('Gasto mensual'),
                  const Spacer(),
                  Text(
                    Formatters.cop(spend!),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  final String text;

  const _Title(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final VoidCallback onRetry;

  const _ErrorBox({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Center(
        child: Column(
          children: [
            const Icon(Icons.cloud_off_outlined, size: 48),
            const SizedBox(height: 12),
            const Text('No pudimos cargar tu información.'),
            TextButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}
