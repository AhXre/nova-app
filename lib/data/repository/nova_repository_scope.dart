import 'package:flutter/widgets.dart';

import 'nova_repository.dart';

/// Makes the repository available to every feature page below the adaptive shell.
class NovaRepositoryScope extends InheritedNotifier<NovaRepository> {
  const NovaRepositoryScope({
    required NovaRepository repository,
    required super.child,
    super.key,
  }) : super(notifier: repository);

  static NovaRepository of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<NovaRepositoryScope>();
    assert(scope?.notifier != null, 'NovaRepositoryScope is missing');
    return scope!.notifier!;
  }

  static NovaRepository? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<NovaRepositoryScope>()
      ?.notifier;
}
