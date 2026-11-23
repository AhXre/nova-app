import 'dart:convert';

/// Parses the pairing code carried by the device QR.
///
/// The backend generates `token_urlsafe(6).upper()[:8]`, so codes may contain
/// uppercase letters, digits, `_` and `-`. Accepted shapes: raw code,
/// `nova://pair?code=...`, `https://host/pair?code=...`, `/pair/<code>` and
/// `{"code":"..."}`.
abstract final class PairingCodeParser {
  // PairDeviceRequest allows 6–64 chars; the current generator emits 8.
  static final RegExp _code = RegExp(r'^[A-Za-z0-9_-]{6,64}$');
  static final RegExp _codeParam = RegExp(r'[?&]code=([^&#]+)');
  static final RegExp _pathCode =
      RegExp(r'/pair(?:ing)?/([A-Za-z0-9_-]{6,64})', caseSensitive: false);

  static String? parse(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    if (_code.hasMatch(value)) return value;

    final uri = Uri.tryParse(value);
    if (uri != null) {
      final fromQuery = uri.queryParameters['code'];
      if (fromQuery != null && _code.hasMatch(fromQuery.trim())) {
        return fromQuery.trim();
      }
      final fromPath = _pathCode.firstMatch(uri.path)?.group(1);
      if (fromPath != null && _code.hasMatch(fromPath)) return fromPath;
    }

    final match = _codeParam.firstMatch(value);
    if (match != null && _code.hasMatch(match.group(1)!.trim())) {
      return match.group(1)!.trim();
    }

    try {
      final decoded = jsonDecode(value);
      if (decoded is Map<String, dynamic>) {
        final code = decoded['code']?.toString().trim();
        if (code != null && _code.hasMatch(code)) return code;
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
