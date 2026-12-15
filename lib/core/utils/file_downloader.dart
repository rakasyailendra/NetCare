import 'dart:typed_data';
import 'file_downloader_stub.dart'
    if (dart.library.js_interop) 'file_downloader_web.dart'
    if (dart.library.io) 'file_downloader_io.dart';

Future<String> downloadExportFile({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) =>
    downloadExportFileImpl(
      bytes: bytes,
      filename: filename,
      mimeType: mimeType,
    );
