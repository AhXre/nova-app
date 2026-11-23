import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'core/layout/adaptive_shell.dart';
import 'core/layout/nova_destination.dart';
import 'core/theme/nova_colors.dart';
import 'core/theme/nova_theme.dart';
import 'core/widgets/nova_icon_button.dart';
import 'data/repository/nova_repository.dart';
import 'data/repository/nova_repository_scope.dart';
import 'features/diagnostics/diagnostics_page.dart';
import 'features/devices/devices_page.dart';
import 'features/editor/editor_page.dart';
import 'features/home/home_page.dart';
import 'features/pairing/pairing_page.dart';
import 'features/settings/settings_page.dart';

class NovaApp extends StatefulWidget {
  const NovaApp({super.key, this.repository});

  /// Injectable for widget tests; production builds use the secure store.
  final NovaRepository? repository;

  @override
  State<NovaApp> createState() => _NovaAppState();
}

class _NovaAppState extends State<NovaApp> {
  static const List<NovaDestination> _destinations = <NovaDestination>[
    NovaDestination(
      label: 'Inicio',
      icon: Icons.graphic_eq,
      selectedIcon: Icons.graphic_eq,
    ),
    NovaDestination(
      label: 'Vincular',
      icon: Icons.qr_code_scanner,
      selectedIcon: Icons.qr_code_scanner,
    ),
    NovaDestination(
      label: 'Editor',
      icon: Icons.edit_calendar,
      selectedIcon: Icons.edit_calendar,
    ),
    NovaDestination(
      label: 'Diagnóstico',
      icon: Icons.cloud_done,
      selectedIcon: Icons.cloud_done,
    ),
    NovaDestination(
      label: 'Dispositivos',
      icon: Icons.developer_board,
      selectedIcon: Icons.developer_board,
    ),
    NovaDestination(
      label: 'Ajustes',
      icon: Icons.tune,
      selectedIcon: Icons.tune,
    ),
  ];

  late final NovaRepository _repository;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? NovaRepository.createDefault();
    unawaited(_repository.restore());
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nova',
      debugShowCheckedModeBanner: false,
      theme: NovaTheme.light,
      home: NovaRepositoryScope(
        repository: _repository,
        child: AdaptiveShell(
          destinations: _destinations,
          selectedIndex: _selectedIndex,
          onDestinationChanged: (int index) {
            setState(() => _selectedIndex = index);
          },
          actions: <Widget>[
            if (_selectedIndex == 0) const _NotificationAction(),
          ],
          child: switch (_selectedIndex) {
            0 => const HomePage(),
            1 => const PairingPage(),
            2 => const EditorPage(),
            3 => const DiagnosticsPage(),
            4 => const DevicesPage(),
            5 => const SettingsPage(),
            _ => const HomePage(),
          },
        ),
      ),
    );
  }
}

class _NotificationAction extends StatelessWidget {
  const _NotificationAction();

  @override
  Widget build(BuildContext context) {
    return NovaIconButton(
      icon: Icons.notifications,
      label: 'Abrir recordatorios (3 pendientes)',
      badge: '3',
      color: NovaColors.primary,
      onPressed: () {},
    );
  }
}
