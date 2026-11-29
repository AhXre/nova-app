/// Port for a native push provider. There is deliberately no Firebase
/// dependency: without a native implementation the port is a no-op and the
/// repository records that fact in diagnostics.
abstract class NovaPushTokenProvider {
  Future<String?> readToken();
}

class NoNativePushTokenProvider implements NovaPushTokenProvider {
  const NoNativePushTokenProvider();

  @override
  Future<String?> readToken() async => null;
}
