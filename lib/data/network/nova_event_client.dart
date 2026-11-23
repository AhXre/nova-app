import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/nova_api_config.dart';
import 'nova_api_exception.dart';

/// One event received on `/ws/v1/events`.
class NovaEvent {
  const NovaEvent(this.type, this.payload);

  final String type;
  final Map<String, dynamic> payload;

  static NovaEvent? fromJson(dynamic raw) {
    final map = raw is Map<String, dynamic>
        ? raw
        : (raw is String ? _tryDecode(raw) : null);
    if (map == null) return null;
    final type = (map['event_type'] ?? map['event'] ?? map['type'])?.toString();
    if (type == null || type.isEmpty) return null;
    return NovaEvent(type, map);
  }

  static Map<String, dynamic>? _tryDecode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }
}

/// The minimal surface the event client needs from a WebSocket. Keeping this
/// port app-owned lets tests simulate drops and close codes without a server.
abstract class NovaWebSocketConnection {
  Stream<dynamic> get stream;
  int? get closeCode;
  Future<void> close([int? closeCode, String? closeReason]);
}

typedef WebSocketChannelFactory = NovaWebSocketConnection Function(
  Uri url,
  List<String> protocols,
);

class _DefaultWebSocketConnection implements NovaWebSocketConnection {
  _DefaultWebSocketConnection(this._channel);

  final WebSocketChannel _channel;

  @override
  Stream<dynamic> get stream => _channel.stream;

  @override
  int? get closeCode => _channel.closeCode;

  @override
  Future<void> close([int? closeCode, String? closeReason]) =>
      _channel.sink.close(closeCode, closeReason);
}

/// WSS wrapper with automatic renewal and bounded reconnect backoff.
///
/// Every connect (initial, after a drop, or after a 4401 close) asks
/// [deviceTokenProvider] for a freshly renewed device JWT; the JWT travels as
/// the second `Sec-WebSocket-Protocol` value.
class NovaEventClient {
  NovaEventClient({
    String? url,
    WebSocketChannelFactory? channelFactory,
    this.allowConnection = true,
    this.deviceTokenProvider,
    this.onUnauthorized,
    this.initialBackoff = const Duration(milliseconds: 500),
    this.maxBackoff = const Duration(seconds: 15),
  })  : _url = Uri.parse(url ?? NovaApiConfig.webSocketUrl),
        _channelFactory = channelFactory ?? _defaultChannelFactory,
        assert(maxBackoff.compareTo(initialBackoff) >= 0);

  final Uri _url;
  final WebSocketChannelFactory _channelFactory;
  final bool allowConnection;

  /// Called before every connection attempt. Implementations must call
  /// `POST /auth/device/refresh` and return the new access token.
  Future<String?> Function()? deviceTokenProvider;

  /// Invoked only when the renewal itself fails with 401 "pairing required".
  void Function()? onUnauthorized;

  final Duration initialBackoff;
  final Duration maxBackoff;

  final StreamController<NovaEvent> _events =
      StreamController<NovaEvent>.broadcast();

  NovaWebSocketConnection? _connection;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnectTimer;
  bool _connecting = false;
  bool _disposed = false;
  bool _hasConnected = false;
  int _generation = 0;
  int _backoffStep = 0;

  static NovaWebSocketConnection _defaultChannelFactory(
    Uri url,
    List<String> protocols,
  ) {
    return _DefaultWebSocketConnection(
      WebSocketChannel.connect(url, protocols: protocols),
    );
  }

  Stream<NovaEvent> get events => _events.stream;
  bool get isConnected => _connection != null;

  /// Publishes an already-decoded event to local consumers. Useful for tests
  /// and for future in-process event bridges; the app still never decides state.
  void emit(NovaEvent event) {
    if (!_events.isClosed) _events.add(event);
  }

  /// Opens the socket after renewing the device token. Called by the repository
  /// after pairing, on restore, on reconnect, and by the backoff timer.
  Future<void> connect({bool retryOnMissingToken = false}) async {
    if (!allowConnection || _disposed || _connecting || isConnected) return;
    _connecting = true;
    try {
      final token = await _provideToken();
      if (token == null || token.isEmpty) {
        // No credentials means "not paired"; only keep retrying when this was
        // a transport retry rather than an explicit connect request.
        if (retryOnMissingToken || _hasConnected) _scheduleReconnect();
        return;
      }
      _open(token);
    } on NovaApiException catch (error) {
      if (_isPairingRequired(error)) {
        onUnauthorized?.call();
      } else {
        _scheduleReconnect();
      }
    } on Object {
      _scheduleReconnect();
    } finally {
      _connecting = false;
    }
  }

  Future<String?> _provideToken() async {
    final provider = deviceTokenProvider;
    if (provider == null) return null;
    return provider();
  }

  void _open(String deviceAccessToken) {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _backoffStep = 0;
    _hasConnected = true;

    final generation = ++_generation;
    final connection = _channelFactory(
      _url,
      <String>['bearer', deviceAccessToken],
    );
    _connection = connection;
    _subscription = connection.stream.listen(
      (dynamic data) {
        final event = NovaEvent.fromJson(data);
        if (event != null && !_events.isClosed) _events.add(event);
      },
      onError: (Object error) {
        if (generation != _generation) return;
        final unauthorized = connection.closeCode == 4401 ||
            error.toString().contains('4401');
        _detachConnection(generation);
        if (unauthorized) {
          unawaited(connect(retryOnMissingToken: true));
        } else {
          _scheduleReconnect();
        }
      },
      onDone: () {
        if (generation != _generation) return;
        final unauthorized = connection.closeCode == 4401;
        _detachConnection(generation);
        if (unauthorized) {
          unawaited(connect(retryOnMissingToken: true));
        } else {
          _scheduleReconnect();
        }
      },
    );
  }

  void _detachConnection(int generation) {
    if (generation != _generation) return;
    // Invalidate this generation so a following onDone after onError is ignored.
    _generation++;
    final subscription = _subscription;
    _subscription = null;
    _connection = null;
    if (subscription != null) unawaited(subscription.cancel());
  }

  void _scheduleReconnect() {
    if (!allowConnection || _disposed || _reconnectTimer?.isActive == true) {
      return;
    }
    final delay = Duration(
      milliseconds: math.min(
        initialBackoff.inMilliseconds * (1 << math.min(_backoffStep, 6)),
        maxBackoff.inMilliseconds,
      ),
    );
    if (_backoffStep < 6) _backoffStep++;
    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      unawaited(connect(retryOnMissingToken: true));
    });
  }

  bool _isPairingRequired(NovaApiException error) =>
      error.kind == NovaApiErrorKind.pairingRequired && error.statusCode == 401;

  /// Stops retries and closes the current socket. A later explicit [connect]
  /// can still start a fresh session after re-pairing.
  void disconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _generation++;
    final subscription = _subscription;
    _subscription = null;
    final connection = _connection;
    _connection = null;
    if (subscription != null) unawaited(subscription.cancel());
    if (connection != null) unawaited(connection.close());
  }

  void dispose() {
    _disposed = true;
    disconnect();
    _events.close();
  }
}
