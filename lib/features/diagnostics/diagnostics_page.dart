import 'package:material_ui/material_ui.dart';

import '../../core/theme/nova_colors.dart';
import '../../core/theme/nova_shape.dart';
import '../../core/theme/nova_spacing.dart';
import '../../core/theme/nova_typography.dart';
import '../../core/widgets/nova_button.dart';
import '../../core/widgets/nova_card.dart';
import '../../core/widgets/nova_state_tile.dart';
import '../../core/widgets/nova_status_pill.dart';
import '../../data/mock/mock_data.dart';

class DiagnosticsPage extends StatefulWidget {
  const DiagnosticsPage({super.key});

  @override
  State<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

class _DiagnosticsPageState extends State<DiagnosticsPage> {
  int _logFilter = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const _PageHeader(),
        const SizedBox(height: NovaSpacing.lg),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final cards = <Widget>[
              const _StatCard(
                icon: Icons.memory,
                status: 'En línea',
                statusColor: NovaColors.primary,
                title: 'Raspberry Pi 4',
                subtitle: 'Nova Sala • v1.4.2',
                rows: <MapEntry<String, String>>[
                  MapEntry<String, String>('Latencia de red', '32ms'),
                  MapEntry<String, String>('Túnel WSS', 'Conectado'),
                ],
              ),
              const _StatCard(
                icon: Icons.sync,
                status: 'Al día',
                statusColor: NovaColors.primary,
                title: 'Sincronización Local',
                subtitle: 'Cursor sync: #0849',
                rows: <MapEntry<String, String>>[
                  MapEntry<String, String>('Outbox pendiente', '0 operaciones'),
                  MapEntry<String, String>('SQLite local', 'OK (48 records)'),
                ],
              ),
              const _StatCard(
                icon: Icons.notifications_active,
                status: 'Activo',
                statusColor: NovaColors.secondary,
                title: 'Canal de Disparo',
                subtitle: 'FCM Push & Daemon local',
                rows: <MapEntry<String, String>>[
                  MapEntry<String, String>('fire_id pool', '3 activos'),
                  MapEntry<String, String>(
                    'Duplicados resueltos',
                    '0 colisiones',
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
          filter: _logFilter,
          onFilterChanged: (int value) => setState(() => _logFilter = value),
        ),
        const SizedBox(height: NovaSpacing.lg),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            if (constraints.maxWidth >= 640) {
              return Row(
                children: <Widget>[
                  Expanded(
                    child: NovaButton(
                      label: 'Forzar sincronización inmediata',
                      icon: Icons.sync,
                      onPressed: () {},
                    ),
                  ),
                  const SizedBox(width: NovaSpacing.sm),
                  Expanded(
                    child: NovaButton(
                      label: 'Descargar informe (.json)',
                      icon: Icons.download,
                      variant: NovaButtonVariant.subtle,
                      onPressed: () {},
                    ),
                  ),
                ],
              );
            }

            return const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                NovaButton(
                  label: 'Forzar sincronización inmediata',
                  icon: Icons.sync,
                ),
                SizedBox(height: NovaSpacing.xs),
                NovaButton(
                  label: 'Descargar informe (.json)',
                  icon: Icons.download,
                  variant: NovaButtonVariant.subtle,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: NovaColors.mist,
                borderRadius: NovaShape.pill,
              ),
              child: Text(
                'Matriz visual activa',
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
                for (final state in NovaMockData.voiceStates)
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
    required this.filter,
    required this.onFilterChanged,
  });

  final int filter;
  final ValueChanged<int> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final entries =
        NovaMockData.logEntries
            .where((entry) => entry.matches(filter))
            .toList();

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
              itemCount: NovaMockData.logFilters.length,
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
                      NovaMockData.logFilters[index],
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
              itemCount: entries.length,
              separatorBuilder: (_, _) => const SizedBox(height: NovaSpacing.xs),
              itemBuilder: (BuildContext context, int index) {
                final entry = entries[index];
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
