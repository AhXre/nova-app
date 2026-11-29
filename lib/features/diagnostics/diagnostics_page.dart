import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/nova_colors.dart';
import '../../core/theme/nova_shape.dart';
import '../../core/theme/nova_spacing.dart';
import '../../core/theme/nova_typography.dart';
import '../../core/widgets/nova_button.dart';
import '../../core/widgets/nova_card.dart';
import '../../core/widgets/nova_icon_button.dart';
import '../../core/widgets/nova_state_tile.dart';
import '../../core/widgets/nova_status_pill.dart';
import '../../data/config/nova_api_config.dart';
import '../../data/export/local_export.dart';
import '../../data/models/log_entry.dart';
import '../../data/models/nova_voice_state.dart';
import '../../data/repository/nova_repository.dart';
import '../../data/repository/nova_repository_scope.dart';

class DiagnosticsPage extends StatefulWidget {
  const DiagnosticsPage({
    this.onBack,
    this.backLabel = 'Volver a ajustes',
    this.exporter,
    super.key,
  });

  /// Return to the destination that opened this sub-page.
  final VoidCallback? onBack;
  final String backLabel;

  /// Injectable so tests can assert a real file write without channels.
  final NovaLocalFileExporter? exporter;

  @override
  State<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

class _DiagnosticsPageState extends State<DiagnosticsPage> {
  int _logFilter = 0;
  bool _healthChecked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_healthChecked) return;
    _healthChecked = true;
    // Refresh the passive probe when diagnostics opens; this only feeds the
    // report and banner, never device state.
    final repository = NovaRepositoryScope.maybeOf(context);
    if (repository != null) unawaited(repository.checkHealth());
  }

  Future<void> _exportReport(NovaRepository repository) async {
    final exporter = widget.exporter ?? const NovaPathProviderExporter();
    final paired = repository.deviceId == null
        ? null
        : repository.deviceById(repository.deviceId!);
    final report = <String, dynamic>{
      'app_version': NovaAppInfo.appVersion,
      'generated_at': DateTime.now().toUtc().toIso8601String(),
      'online': repository.isOnline,
      'origin': repository.origin.wireValue,
      'device_id': repository.deviceId,
      'device_name': paired?.name,
      'health': repository.healthStatus.name,
      'health_probe': repository.lastHealthProbe?.toJson(),
      'app_state': repository.lastState,
      'last_state': repository.lastState,
      'last_seen_at': repository.lastSeenAt?.toUtc().toIso8601String(),
      'sync_cursor': repository.syncCursor,
      'outbox_pending': repository.pendingCount,
      'event_stream_connected': repository.isEventStreamConnected,
      'push_token_status': repository.pushTokenStatus,
      'reminders': repository.reminders.length,
      'fire_events': repository.fireEvents
          .map(
            (event) => <String, dynamic>{
              'fire_id': event.fireId,
              'reminder_id': event.reminderId,
              'due_at': event.dueAt?.toUtc().toIso8601String(),
              'received_at': event.receivedAt.toUtc().toIso8601String(),
            },
          )
          .toList(),
      'recent_events': repository.recentEvents
          .map(
            (entry) => <String, dynamic>{
              'time': entry.time,
              'badge': entry.badge,
              'message': entry.message,
              'categories': entry.categories.map((item) => item.name).toList(),
            },
          )
          .toList(),
    };
    final path = await exporter.writeText(
      'nova-diagnostico.json',
      const JsonEncoder.withIndent('  ').convert(report),
    );
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        key: const Key('diagnostics-report-notice'),
        content: Text('Informe guardado: $path'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = NovaRepositoryScope.of(context);
    final canUseNetwork = repository.isOnline;
    final networkActions = <Widget>[
      NovaButton(
        key: const Key('diagnostics-force-sync'),
        label: 'Forzar sincronización inmediata',
        icon: Icons.sync,
        onPressed: canUseNetwork
            ? () {
                unawaited(repository.replayOutbox());
                unawaited(repository.syncChanges());
              }
            : null,
      ),
      NovaButton(
        key: const Key('diagnostics-download-report'),
        label: 'Descargar informe (.json)',
        icon: Icons.download,
        variant: NovaButtonVariant.subtle,
        onPressed: canUseNetwork
            ? () => unawaited(_exportReport(repository))
            : null,
      ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _PageHeader(onBack: widget.onBack, backLabel: widget.backLabel),
        const SizedBox(height: NovaSpacing.lg),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final paired = repository.deviceId == null
                ? null
                : repository.deviceById(repository.deviceId!);
            final lastSeen = repository.lastSeenAt?.toLocal().toString() ?? '—';
            final cards = <Widget>[
              _StatCard(
                icon: Icons.memory,
                status: canUseNetwork ? 'En línea' : 'Sin conexión',
                statusColor: canUseNetwork ? NovaColors.primary : NovaColors.muted,
                title: paired?.name ?? 'Sin dispositivo vinculado',
                subtitle: '${repository.lastState ?? 'Sin estado'} • '
                    '${paired?.appVersion ?? NovaAppInfo.appVersion}',
                rows: <MapEntry<String, String>>[
                  MapEntry<String, String>('Salud', repository.healthLabel),
                  MapEntry<String, String>('Último estado', repository.lastState ?? '—'),
                  MapEntry<String, String>('Última conexión', lastSeen),
                  MapEntry<String, String>(
                    'Túnel WSS',
                    repository.isEventStreamConnected ? 'Conectado' : 'Desconectado',
                  ),
                ],
              ),
              _StatCard(
                icon: Icons.sync,
                status: repository.pendingCount == 0 ? 'Al día' : 'Pendiente',
                statusColor: repository.pendingCount == 0
                    ? NovaColors.primary
                    : NovaColors.secondary,
                title: 'Sincronización Local',
                subtitle: 'Cursor sync: #${repository.syncCursor}',
                rows: <MapEntry<String, String>>[
                  MapEntry<String, String>(
                    'Outbox pendiente',
                    '${repository.pendingCount} operaciones',
                  ),
                  MapEntry<String, String>(
                    'Interacciones sincronizadas',
                    '${repository.turns.length} registros',
                  ),
                ],
              ),
              _StatCard(
                icon: Icons.notifications_active,
                status: repository.fireEvents.isEmpty ? 'Inactivo' : 'Activo',
                statusColor: NovaColors.secondary,
                title: 'Canal de Disparo',
                subtitle: repository.pushTokenStatus,
                rows: <MapEntry<String, String>>[
                  MapEntry<String, String>(
                    'Disparos recibidos',
                    '${repository.fireEvents.length}',
                  ),
                  MapEntry<String, String>(
                    'Último fire_id',
                    repository.fireEvents.isEmpty
                        ? '—'
                        : repository.fireEvents.first.fireId,
                  ),
                ],
              ),
            ];

            if (constraints.maxWidth >= 900) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (final card in cards) Expanded(child: card),
                ],
              );
            }

            return Column(
              children: <Widget>[
                for (final card in cards)
                  Padding(
                    padding: const EdgeInsets.only(bottom: NovaSpacing.sm),
                    child: card,
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: NovaSpacing.lg),
        const _StateMatrix(),
        const SizedBox(height: NovaSpacing.lg),
        _EventLog(
          entries: repository.recentEvents,
          filter: _logFilter,
          onFilterChanged: (int value) => setState(() => _logFilter = value),
        ),
        const SizedBox(height: NovaSpacing.lg),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final actions = constraints.maxWidth >= 640
                ? Row(
                    children: <Widget>[
                      Expanded(child: networkActions.first),
                      const SizedBox(width: NovaSpacing.sm),
                      Expanded(child: networkActions.last),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      networkActions.first,
                      const SizedBox(height: NovaSpacing.xs),
                      networkActions.last,
                    ],
                  );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                actions,
                if (!canUseNetwork) ...<Widget>[
                  const SizedBox(height: NovaSpacing.xs),
                  Text(
                    'Requiere conexión',
                    style: NovaTypography.caption.copyWith(
                      color: NovaColors.muted,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({this.onBack, required this.backLabel});

  final VoidCallback? onBack;
  final String backLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (onBack != null) ...<Widget>[
          NovaIconButton(
            icon: Icons.arrow_back,
            label: backLabel,
            onPressed: onBack,
            size: 22,
          ),
          const SizedBox(width: NovaSpacing.xs),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Diagnóstico y Sincronización',
                style: NovaTypography.headlineLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Salud del nodo central, pipeline y telemetría en tiempo real',
                style: NovaTypography.bodyMedium.copyWith(
                  color: NovaColors.muted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: NovaSpacing.xs),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: NovaColors.mist,
            borderRadius: NovaShape.pill,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: NovaColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Nodo vivo',
                style: NovaTypography.labelSmall.copyWith(
                  color: NovaColors.primary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.status,
    required this.statusColor,
    required this.title,
    required this.subtitle,
    required this.rows,
  });

  final IconData icon;
  final String status;
  final Color statusColor;
  final String title;
  final String subtitle;
  final List<MapEntry<String, String>> rows;

  @override
  Widget build(BuildContext context) {
    return NovaCard(
      padding: const EdgeInsets.all(NovaSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: NovaColors.mist,
                  borderRadius: NovaShape.control,
                ),
                child: Icon(icon, size: 20, color: NovaColors.primary),
              ),
              const Spacer(),
              NovaStatusPill(label: status, color: statusColor),
            ],
          ),
          const SizedBox(height: NovaSpacing.md),
          Text(title, style: NovaTypography.titleMedium),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: NovaTypography.caption.copyWith(color: NovaColors.muted),
          ),
          const SizedBox(height: NovaSpacing.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: NovaColors.mist,
              borderRadius: NovaShape.medium,
            ),
            child: Column(
              children: <Widget>[
                for (final row in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            row.key,
                            style: NovaTypography.caption.copyWith(
                              color: NovaColors.muted,
                            ),
                          ),
                        ),
                        Text(row.value, style: NovaTypography.labelSmall),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StateMatrix extends StatelessWidget {
  const _StateMatrix();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Estados Canónicos de Nova',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: NovaTypography.headlineMedium,
                      ),
                      Text(
                        '(7 modos)',
                        style: NovaTypography.caption.copyWith(
                          color: NovaColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: NovaSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: NovaColors.mist,
                    borderRadius: NovaShape.pill,
                  ),
                  child: Text(
                    '7 canónicos',
                    style: NovaTypography.caption.copyWith(
                      color: NovaColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: NovaSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: NovaColors.mist,
                borderRadius: NovaShape.pill,
              ),
              child: Text(
                'Vista previa — no cambia el estado del dispositivo',
                style: NovaTypography.caption.copyWith(
                  color: NovaColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: NovaSpacing.sm),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final width = constraints.maxWidth;
            final columns = width < 600 ? 2 : width < 900 ? 4 : 7;
            return GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: columns,
              mainAxisExtent: 116,
              crossAxisSpacing: NovaSpacing.xs,
              mainAxisSpacing: NovaSpacing.xs,
              children: <Widget>[
                for (final state in NovaVoiceState.values)
                  NovaStateTile(state: state, showHex: true),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _EventLog extends StatelessWidget {
  const _EventLog({
    required this.entries,
    required this.filter,
    required this.onFilterChanged,
  });

  static const List<String> filters = <String>[
    'Todos',
    'WebSocket',
    'Sync / Cursor',
    'Recordatorios',
    'Errores',
    'Salud',
  ];

  final List<LogEntry> entries;
  final int filter;
  final ValueChanged<int> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final visible = entries.where((entry) => entry.matches(filter)).toList();

    return NovaCard(
      padding: const EdgeInsets.all(NovaSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.terminal,
                size: 20,
                color: NovaColors.primary,
              ),
              const SizedBox(width: NovaSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Registro de Eventos en Vivo',
                      style: NovaTypography.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Streaming continuo de WebSocket y SQLite Outbox',
                      style: NovaTypography.caption.copyWith(
                        color: NovaColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: NovaSpacing.md),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: filters.length,
              separatorBuilder: (_, _) => const SizedBox(width: 4),
              itemBuilder: (BuildContext context, int index) {
                final selected = index == filter;
                return InkWell(
                  onTap: () => onFilterChanged(index),
                  borderRadius: NovaShape.control,
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: selected ? NovaColors.primary : NovaColors.mist,
                      borderRadius: NovaShape.control,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      filters[index],
                      style: NovaTypography.caption.copyWith(
                        color: selected ? Colors.white : NovaColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: NovaSpacing.sm),
          Container(
            height: 288,
            width: double.infinity,
            padding: const EdgeInsets.all(NovaSpacing.md),
            decoration: BoxDecoration(
              color: NovaColors.mist,
              borderRadius: NovaShape.control,
            ),
            child: ListView.separated(
              itemCount: visible.length,
              separatorBuilder: (_, _) => const SizedBox(height: NovaSpacing.xs),
              itemBuilder: (BuildContext context, int index) {
                final entry = visible[index];
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '[${entry.time}]',
                      style: NovaTypography.mono.copyWith(
                        fontSize: 11,
                        color: NovaColors.muted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: NovaColors.surface,
                        borderRadius: NovaShape.checkbox,
                      ),
                      child: Text(
                        entry.badge,
                        style: NovaTypography.mono.copyWith(
                          fontSize: 10,
                          color: NovaColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        entry.message,
                        style: NovaTypography.mono.copyWith(
                          fontSize: 11,
                          color: NovaColors.ink,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
