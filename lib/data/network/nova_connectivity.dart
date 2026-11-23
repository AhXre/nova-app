import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Connectivity port. The repository replays its outbox when [isOnline] flips.
abstract class NovaConnectivity {
  Stream<bool> get onConnectionChanged;
  Future<bool> isOnline();
  void dispose();
}

class PluginConnectivity implements NovaConnectivity {
  PluginConnectivity({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity() {
    _subscription = _connectivity.onConnectivityChanged.listen(
      (List<ConnectivityResult> results) => _controller.add(_anyOnline(results)),
      onError: (Object _) => _controller.add(true),
    );
  }

  final Connectivity _connectivity;
  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  static bool _anyOnline(List<ConnectivityResult> results) =>
      results.any((ConnectivityResult result) => result != ConnectivityResult.none);

  @override
  Stream<bool> get onConnectionChanged => _controller.stream;

  @override
  Future<bool> isOnline() async {
    try {
      return _anyOnline(await _connectivity.checkConnectivity());
    } on Object {
      // No plugin in tests / unsupported desktop: assume connectivity so the
      // API layer can report the real failure.
      return true;
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _controller.close();
  }
}

class FakeConnectivity implements NovaConnectivity {
  FakeConnectivity({this._online = true});

  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  bool _online;

  @override
  Stream<bool> get onConnectionChanged => _controller.stream;

  @override
  Future<bool> isOnline() async => _online;

  void setOnline(bool value) {
    if (_online == value) return;
    _online = value;
    _controller.add(value);
  }

  @override
  void dispose() => _controller.close();
}
