/// Stable categories so pages can render distinct 401 / 409 / offline states.
enum NovaApiErrorKind {
  invalidCode,
  authentication,
  rateLimited,
  conflict,
  pairingRequired,
  offline,
  validation,
  server,
  unknown,
}

class NovaApiException implements Exception {
  const NovaApiException(
    this.kind,
    this.message, {
    this.statusCode,
  });

  final NovaApiErrorKind kind;
  final String message;
  final int? statusCode;

  bool get isPermanent => kind == NovaApiErrorKind.invalidCode ||
      kind == NovaApiErrorKind.authentication ||
      kind == NovaApiErrorKind.conflict ||
      kind == NovaApiErrorKind.pairingRequired ||
      kind == NovaApiErrorKind.validation;

  @override
  String toString() => 'NovaApiException($kind, $statusCode): $message';
}

NovaApiException novaExceptionFromStatus(int statusCode, String message) {
  switch (statusCode) {
    case 401:
      if (message.toLowerCase().contains('pairing required')) {
        return NovaApiException(
          NovaApiErrorKind.pairingRequired,
          'Necesitas volver a vincular el dispositivo con un QR nuevo.',
          statusCode: statusCode,
        );
      }
      return NovaApiException(
        NovaApiErrorKind.invalidCode,
        'El código no es válido o ya expiró.',
        statusCode: statusCode,
      );
    case 403:
      return NovaApiException(
        NovaApiErrorKind.pairingRequired,
        'La conexión fue revocada; vuelve a vincular el dispositivo.',
        statusCode: statusCode,
      );
    case 409:
      return NovaApiException(
        NovaApiErrorKind.conflict,
        'Este dispositivo pertenece a otra cuenta o ya está vinculado.',
        statusCode: statusCode,
      );
    case 422:
      return NovaApiException(
        NovaApiErrorKind.validation,
        message,
        statusCode: statusCode,
      );
    case 429:
      return NovaApiException(
        NovaApiErrorKind.rateLimited,
        'Demasiados intentos. Espera un momento y vuelve a intentarlo.',
        statusCode: statusCode,
      );
    default:
      return NovaApiException(
        NovaApiErrorKind.server,
        message,
        statusCode: statusCode,
      );
  }
}
