import 'dart:typed_data';

Future<String> downloadExportFileImpl({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) async {
  throw UnsupportedError('Download tidak didukung pada platform ini.');
}
