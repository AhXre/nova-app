import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Minimal port used by CSV and report export. Injectable so widget tests can
/// assert that an empty search never creates a file without touching a
/// platform channel.
abstract class NovaLocalFileExporter {
  Future<String> writeText(String fileName, String content);
}

class NovaPathProviderExporter implements NovaLocalFileExporter {
  const NovaPathProviderExporter();

  @override
  Future<String> writeText(String fileName, String content) async {
    final directory = await getApplicationDocumentsDirectory();
    final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File('${directory.path}${Platform.pathSeparator}$safeName');
    await file.writeAsString(content);
    return file.path;
  }
}
