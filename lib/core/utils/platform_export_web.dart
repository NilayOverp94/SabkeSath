import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

/// Downloads QR PNG bytes in the browser (iOS Safari also shows long-press modal).
Future<String> saveQrBytes(Uint8List pngBytes, String fileName) async {
  final blob = web.Blob(
    <JSAny>[pngBytes.toJS].toJS,
    web.BlobPropertyBag(type: 'image/png'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = '$fileName.png';
  anchor.click();
  web.URL.revokeObjectURL(url);
  return 'QR downloaded (on iPhone, you can also long-press the QR)';
}

/// Downloads UTF-8 BOM CSV in the browser so Excel opens ₹ symbols cleanly.
Future<String> exportCsvFile(String csvContent, String fileName) async {
  final bytes = Uint8List.fromList(<int>[0xEF, 0xBB, 0xBF, ...utf8.encode(csvContent)]);
  final blob = web.Blob(
    <JSAny>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'text/csv;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = fileName;
  anchor.click();
  web.URL.revokeObjectURL(url);
  return 'Downloaded $fileName';
}
