import 'package:material_ui/material_ui.dart';

import '../../core/theme/nova_colors.dart';
import '../../core/theme/nova_shape.dart';
import '../../core/theme/nova_spacing.dart';
import '../../core/theme/nova_typography.dart';
import '../../core/widgets/nova_button.dart';
import '../../core/widgets/nova_card.dart';
import '../../core/widgets/nova_icon_button.dart';
import '../../core/widgets/nova_key_value_row.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  final TextEditingController _contentController = TextEditingController(
    text: 'Llamar al dentista',
  );
  int _strategy = 0;

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Header(onBack: () {}),
        const SizedBox(height: NovaSpacing.sm),
        const _OfflineBanner(),
        const SizedBox(height: NovaSpacing.md),
        _ContentCard(controller: _contentController),
        const SizedBox(height: NovaSpacing.md),
        _ConflictCard(strategy: _strategy, onChanged: (int value) {
          setState(() => _strategy = value);
        }),
        const SizedBox(height: NovaSpacing.lg),
        const _DedupCard(),
        const SizedBox(height: NovaSpacing.lg),
        NovaButton(label: 'Guardar en Outbox local', icon: Icons.save, onPressed: () {}),
        const SizedBox(height: NovaSpacing.xs),
        NovaButton(
          label: 'Eliminar recordatorio (Crear Tombstone)',
          icon: Icons.delete_outline,
          variant: NovaButtonVariant.destructive,
          onPressed: () {},
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        NovaIconButton(
          icon: Icons.arrow_back,
          label: 'Volver a lista',
          onPressed: onBack,
          size: 22,
        ),
        const SizedBox(width: NovaSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    'Outbox',
                    style: NovaTypography.caption.copyWith(
                      color: NovaColors.muted,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right,
                    size: 12,
                    color: NovaColors.muted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Editar',
                    style: NovaTypography.caption.copyWith(
                      color: NovaColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'Editor de Recordatorio',
                style: NovaTypography.headlineMedium,
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: NovaColors.mist,
            borderRadius: NovaShape.pill,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.cloud_off,
                size: 16,
                color: NovaColors.secondary,
              ),
              const SizedBox(width: 4),
              Text(
                'Local',
                style: NovaTypography.labelSmall.copyWith(
                  color: NovaColors.secondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return NovaCard(
      padding: const EdgeInsets.all(NovaSpacing.md),
      color: NovaColors.mist,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: NovaColors.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.wifi_off,
              size: 18,
              color: NovaColors.secondary,
            ),
          ),
          const SizedBox(width: NovaSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Modo sin conexión activo',
                  style: NovaTypography.labelLarge,
                ),
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(
                    style: NovaTypography.caption.copyWith(
                      color: NovaColors.muted,
                    ),
                    children: <InlineSpan>[
                      const TextSpan(
                        text:
                            'Los cambios se guardan en SQLite local outbox y sincronizan al reconectar (vía ',
                      ),
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: NovaColors.surface,
                            borderRadius: NovaShape.checkbox,
                          ),
                          child: Text(
                            'GET /sync?since=cursor',
                            style: NovaTypography.mono.copyWith(fontSize:10),
                          ),
                        ),
                      ),
                      const TextSpan(text: ').'),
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

class _ContentCard extends StatelessWidget {
  const _ContentCard({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return NovaCard(
      padding: const EdgeInsets.all(NovaSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'Contenido del recordatorio',
                style: NovaTypography.titleMedium,
              ),
              const Spacer(),
              Text(
                'Requerido',
                style: NovaTypography.caption.copyWith(
                  color: NovaColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: NovaSpacing.sm),
          Stack(
            children: <Widget>[
              TextField(
                controller: controller,
                style: NovaTypography.titleMedium,
                decoration: InputDecoration(
                  hintText: 'Ej: Tomar medicamento o llamar al dentista',
                  hintStyle: NovaTypography.bodyMedium.copyWith(
                    color: NovaColors.muted,
                  ),
                  filled: true,
                  fillColor: NovaColors.surface,
                  contentPadding: const EdgeInsets.only(
                    left: NovaSpacing.md,
                    right: 56,
                    top: 16,
                    bottom: 16,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: NovaShape.medium,
                    borderSide: const BorderSide(color: NovaColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: NovaShape.medium,
                    borderSide: const BorderSide(
                      color: NovaColors.primary,
                      width: 2,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 10,
                top: 8,
                child: NovaIconButton(
                  icon: Icons.mic,
                  label: 'Dictar por voz',
                  onPressed: () {},
                  color: NovaColors.primary,
                  size: 18,
                ),
              ),
            ],
          ),
          const SizedBox(height: NovaSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: _ReadonlyField(
                  label: 'Fecha',
                  value: '14 Oct 2025',
                  icon: Icons.calendar_today,
                ),
              ),
              const SizedBox(width: NovaSpacing.sm),
              Expanded(
                child: _ReadonlyField(
                  label: 'Hora',
                  value: '17:00',
                  icon: Icons.schedule,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReadonlyField extends StatelessWidget {
  const _ReadonlyField({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {},
      borderRadius: NovaShape.medium,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: NovaColors.mist,
          borderRadius: NovaShape.medium,
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: NovaColors.primary),
            const SizedBox(width: NovaSpacing.xs),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  label,
                  style: NovaTypography.caption.copyWith(
                    color: NovaColors.muted,
                  ),
                ),
                Text(value, style: NovaTypography.labelSmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ConflictCard extends StatelessWidget {
  const _ConflictCard({required this.strategy, required this.onChanged});

  final int strategy;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return NovaCard(
      padding: const EdgeInsets.all(NovaSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.call_split,
                size: 20,
                color: NovaColors.secondary,
              ),
              const SizedBox(width: NovaSpacing.xs),
              Text('Resolución de conflictos', style: NovaTypography.titleMedium),
            ],
          ),
          const SizedBox(height: NovaSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: NovaColors.secondaryContainer,
              borderRadius: NovaShape.pill,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: NovaColors.secondary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'Última versión aceptada por servidor prevalece',
                  style: NovaTypography.caption.copyWith(
                    color: NovaColors.onSecondaryContainer,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: NovaSpacing.sm),
          _RadioRow(
            title: 'Mantener versión servidor',
            subtitle: 'v2 — Editada en Desktop hace 2 min',
            selected: strategy == 0,
            onTap: () => onChanged(0),
          ),
          const SizedBox(height: NovaSpacing.xs),
          _RadioRow(
            title: 'Sobrescribir con cambios locales',
            subtitle: 'v3 pendiente en outbox local de móvil',
            selected: strategy == 1,
            onTap: () => onChanged(1),
          ),
        ],
      ),
    );
  }
}

class _RadioRow extends StatelessWidget {
  const _RadioRow({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: NovaShape.control,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? NovaColors.mist : NovaColors.mist.withValues(alpha:0.5),
          borderRadius: NovaShape.control,
        ),
        child: Row(
          children: <Widget>[
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              size: 20,
              color: selected ? NovaColors.primary : NovaColors.border,
            ),
            const SizedBox(width: NovaSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: NovaTypography.labelLarge),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: NovaTypography.caption.copyWith(
                      color: NovaColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DedupCard extends StatelessWidget {
  const _DedupCard();

  @override
  Widget build(BuildContext context) {
    return NovaCard(
      padding: const EdgeInsets.all(NovaSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.fingerprint,
                size: 18,
                color: NovaColors.primary,
              ),
              const SizedBox(width: NovaSpacing.xs),
              Text(
                'Control de Desduplicación',
                style: NovaTypography.titleMedium,
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: NovaColors.mist,
                  borderRadius: NovaShape.pill,
                ),
                child: Text(
                  'SQLite v2',
                  style: NovaTypography.caption.copyWith(
                    color: NovaColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: NovaSpacing.lg, color: NovaColors.border),
          const NovaKeyValueRow(label: 'Origen', value: 'Móvil (Flutter App)'),
          const NovaKeyValueRow(
            label: 'Versión servidor',
            value: 'v2 (Consistente)',
          ),
          const NovaKeyValueRow(
            label: 'fire_id único',
            value: 'fire-992a-3021',
            mono: true,
            valueColor: NovaColors.primary,
          ),
          const NovaKeyValueRow(
            label: 'Política de borrado',
            value: 'Tombstone (deleted_at)',
            valueColor: NovaColors.ink,
          ),
        ],
      ),
    );
  }
}
