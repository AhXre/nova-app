import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'core/layout/adaptive_shell.dart';
import 'core/layout/nova_destination.dart';
import 'core/theme/nova_colors.dart';
import 'core/theme/nova_theme.dart';
import 'core/widgets/nova_icon_button.dart';
import 'core/widgets/nova_offline_banner.dart';
import 'data/models/reminder.dart';
import 'features/account/account_sheet.dart';
import 'data/repository/nova_repository.dart';
import 'data/repository/nova_repository_scope.dart';
import 'features/diagnostics/diagnostics_page.dart';
import 'features/devices/devices_page.dart';
import 'features/editor/editor_page.dart';
import 'features/home/home_page.dart';
import 'features/pairing/pairing_page.dart';
import 'features/reminders/reminders_page.dart';
import 'features/settings/settings_page.dart';

enum _NovaSubPage { pairing, editor, diagnostics }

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
      label: 'Recordatorios',
      icon: Icons.event_note,
      selectedIcon: Icons.event_note,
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
  _NovaSubPage? _subPage;
  Reminder? _editingReminder;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? NovaRepository.createDefault();
    unawaited(_repository.restore());
  }

  void _openSubPage(_NovaSubPage page, {Reminder? reminder}) {
    setState(() {
      _editingReminder = reminder;
      _subPage = page;
    });
  }

  void _closeSubPage() {
    setState(() {
      _subPage = null;
      _editingReminder = null;
    });
  }

  void _changeDestination(int index) {
    setState(() {
      _selectedIndex = index;
      _subPage = null;
      _editingReminder = null;
    });
  }

  Widget _buildPage(VoidCallback onOpenAccount) {
    void openPairing() {
      if (!_repository.isUserAuthenticated) {
        onOpenAccount();
        return;
      }
      _openSubPage(_NovaSubPage.pairing);
    }

    final subPage = _subPage;
    if (subPage != null) {
      final fromHome = _selectedIndex == 0;
      return switch (subPage) {
        _NovaSubPage.pairing => PairingPage(
          onBack: _closeSubPage,
          backLabel: fromHome ? 'Volver a inicio' : 'Volver a dispositivos',
        ),
        _NovaSubPage.editor => EditorPage(
          reminder: _editingReminder,
          onBack: _closeSubPage,
        ),
        _NovaSubPage.diagnostics => DiagnosticsPage(
          onBack: _closeSubPage,
          backLabel: fromHome ? 'Volver a inicio' : 'Volver a ajustes',
        ),
      };
    }

    return switch (_selectedIndex) {
      0 => HomePage(
        onOpenPairing: openPairing,
        onOpenDiagnostics: () => _openSubPage(_NovaSubPage.diagnostics),
        onOpenEditor: (Reminder? reminder) =>
            _openSubPage(_NovaSubPage.editor, reminder: reminder),
      ),
      1 => RemindersPage(
        onEditReminder: (Reminder? reminder) =>
            _openSubPage(_NovaSubPage.editor, reminder: reminder),
      ),
      2 => DevicesPage(onOpenAccount: onOpenAccount),
      3 => SettingsPage(
        onOpenDiagnostics: () => _openSubPage(_NovaSubPage.diagnostics),
        onOpenAccount: onOpenAccount,
      ),
      _ => HomePage(
        onOpenPairing: openPairing,
        onOpenDiagnostics: () => _openSubPage(_NovaSubPage.diagnostics),
        onOpenEditor: (Reminder? reminder) =>
            _openSubPage(_NovaSubPage.editor, reminder: reminder),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nova',
      debugShowCheckedModeBanner: false,
      theme: NovaTheme.light,
      home: NovaRepositoryScope(
        repository: _repository,
        child: Builder(
          builder: (BuildContext appContext) {
            void openAccount() => unawaited(showAccountSheet(appContext));

            return AdaptiveShell(
              destinations: _destinations,
              selectedIndex: _selectedIndex,
              onDestinationChanged: _changeDestination,
              onOpenAccount: openAccount,
              actions: <Widget>[
                if (_subPage == null && _selectedIndex == 0)
                  const _NotificationAction(),
              ],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const NovaOfflineBanner(),
                  _buildPage(openAccount),
                ],
              ),
            );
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
