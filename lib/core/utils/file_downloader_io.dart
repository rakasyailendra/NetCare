import 'dart:io';
import 'dart:typed_data';

Future<String> downloadExportFileImpl({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) async {
  Directory targetDir = Directory.systemTemp;
  final userProfile =
      Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
  if (userProfile != null && userProfile.isNotEmpty) {
    final downloads =
        Directory('$userProfile${Platform.pathSeparator}Downloads');
    if (await downloads.exists()) {
      targetDir = downloads;
    }
  }
  final file = File('${targetDir.path}${Platform.pathSeparator}$filename');
  await file.writeAsBytes(bytes, flush: true);
  return 'File tersimpan di: ${file.path}';
}
