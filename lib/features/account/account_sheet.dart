import 'package:material_ui/material_ui.dart';

import '../../core/theme/nova_colors.dart';
import '../../core/theme/nova_shape.dart';
import '../../core/theme/nova_spacing.dart';
import '../../core/theme/nova_typography.dart';
import '../../core/widgets/nova_button.dart';
import '../../core/widgets/nova_icon_button.dart';
import '../../data/repository/nova_repository.dart';
import '../../data/repository/nova_repository_scope.dart';

/// Account modal shared by the profile avatar, Settings and Devices gate.
Future<void> showAccountSheet(BuildContext context) {
  // Bottom sheets are overlay routes, so they do not inherit the caller's
  // InheritedWidgets. Carry the repository into the modal explicitly.
  final repository = NovaRepositoryScope.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => NovaRepositoryScope(
      repository: repository,
      child: const AccountSheet(),
    ),
  );
}

class AccountSheet extends StatefulWidget {
  const AccountSheet({super.key});

  @override
  State<AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<AccountSheet> {
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  bool _signUpMode = false;
  String? _localError;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController();
    _passwordController = TextEditingController();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (!email.contains('@')) {
      setState(() => _localError = 'Introduce un correo electrónico válido.');
      return;
    }
    if (_signUpMode && password.length < 8) {
      setState(
        () => _localError = 'La contraseña debe tener al menos 8 caracteres.',
      );
      return;
    }
    setState(() => _localError = null);
    final repository = NovaRepositoryScope.of(context);
    if (_signUpMode) {
      await repository.signUp(email, password);
    } else {
      await repository.signIn(email, password);
    }
    if (!mounted) return;
    if (repository.isUserAuthenticated) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _signOut() async {
    setState(() => _localError = null);
    await NovaRepositoryScope.of(context).signOut();
    if (!mounted) return;
    _passwordController.clear();
    setState(() => _signUpMode = false);
  }

  @override
  Widget build(BuildContext context) {
    final repository = NovaRepositoryScope.of(context);
    final status = repository.pairingStatus;
    final canUseNetwork = repository.isOnline;
    final busy =
        status == PairingStatus.signingIn ||
        status == PairingStatus.registering ||
        status == PairingStatus.signingOut;
    final message = _localError ?? repository.pairingMessage;

    return Container(
      key: const Key('account-sheet'),
      decoration: BoxDecoration(
        color: NovaColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(NovaSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: NovaColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: NovaSpacing.sm),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Mi cuenta',
                      style: NovaTypography.headlineMedium,
                    ),
                  ),
                  NovaIconButton(
                    icon: Icons.close,
                    label: 'Cerrar cuenta',
                    onPressed: () => Navigator.of(context).pop(),
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: NovaSpacing.sm),
              if (message != null) ...<Widget>[
                Container(
                  key: const Key('account-message'),
                  padding: const EdgeInsets.all(NovaSpacing.sm),
                  decoration: BoxDecoration(
                    color: NovaColors.errorContainer,
                    borderRadius: NovaShape.control,
                  ),
                  child: Text(
                    message,
                    style: NovaTypography.bodyMedium.copyWith(
                      color: NovaColors.onErrorContainer,
                    ),
                  ),
                ),
                const SizedBox(height: NovaSpacing.sm),
              ],
              if (!repository.isUserAuthenticated) ...<Widget>[
                Text(
                  _signUpMode ? 'Crear cuenta' : 'Iniciar sesión',
                  style: NovaTypography.titleMedium,
                ),
                const SizedBox(height: NovaSpacing.xs),
                Text(
                  _signUpMode
                      ? 'Regístrate para autorizar tu asistente.'
                      : 'Accede con tu correo y contraseña de Nova.',
                  style: NovaTypography.bodyMedium.copyWith(
                    color: NovaColors.muted,
                  ),
                ),
                const SizedBox(height: NovaSpacing.sm),
                TextField(
                  key: const Key('account-email-field'),
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: 'Correo electrónico',
                    prefixIcon: Icon(Icons.alternate_email),
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: NovaSpacing.xs),
                TextField(
                  key: const Key('account-password-field'),
                  controller: _passwordController,
                  decoration: const InputDecoration(
                    labelText: 'Contraseña',
                    prefixIcon: Icon(Icons.lock_outline),
                    border: OutlineInputBorder(),
                  ),
                  obscureText: true,
                ),
                const SizedBox(height: NovaSpacing.sm),
                NovaButton(
                  key: const Key('account-submit-button'),
                  label: switch (status) {
                    PairingStatus.registering => 'Creando cuenta…',
                    PairingStatus.signingIn => 'Iniciando sesión…',
                    _ => _signUpMode ? 'Crear cuenta' : 'Iniciar sesión',
                  },
                  icon: _signUpMode ? Icons.person_add : Icons.login,
                  onPressed: !canUseNetwork || busy ? null : _submit,
                ),
                const SizedBox(height: NovaSpacing.xs),
                NovaButton(
                  key: const Key('account-mode-toggle'),
                  label: _signUpMode
                      ? 'Ya tengo cuenta · Iniciar sesión'
                      : '¿No tienes cuenta? Crear una',
                  icon: _signUpMode ? Icons.login : Icons.person_add,
                  variant: NovaButtonVariant.subtle,
                  height: 44,
                  onPressed: !canUseNetwork || busy
                      ? null
                      : () => setState(() => _signUpMode = !_signUpMode),
                ),
                if (!canUseNetwork) ...<Widget>[
                  const SizedBox(height: NovaSpacing.xs),
                  Text(
                    'Requiere conexión para iniciar sesión o registrarse.',
                    style: NovaTypography.caption.copyWith(
                      color: NovaColors.muted,
                    ),
                  ),
                ],
              ] else ...<Widget>[
                Text('Sesión iniciada', style: NovaTypography.titleMedium),
                const SizedBox(height: NovaSpacing.xs),
                Text(
                  'Tu cuenta autoriza el dispositivo y los ajustes.',
                  style: NovaTypography.bodyMedium.copyWith(
                    color: NovaColors.muted,
                  ),
                ),
                const SizedBox(height: NovaSpacing.sm),
                NovaButton(
                  key: const Key('account-signout-button'),
                  label: status == PairingStatus.signingOut
                      ? 'Cerrando sesión…'
                      : 'Cerrar sesión',
                  icon: Icons.logout,
                  variant: NovaButtonVariant.destructive,
                  height: 44,
                  onPressed:
                      !canUseNetwork || status == PairingStatus.signingOut
                      ? null
                      : _signOut,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
