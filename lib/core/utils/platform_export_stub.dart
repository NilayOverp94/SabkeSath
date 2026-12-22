import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Saves QR PNG bytes to the device photo gallery on Android/iOS.
Future<String> saveQrBytes(Uint8List pngBytes, String fileName) async {
  await Gal.putImageBytes(pngBytes, name: fileName);
  return 'Saved to Gallery';
}

/// Shares a UTF-8 CSV (with BOM for clean Excel ₹ rendering) on mobile.
Future<String> exportCsvFile(String csvContent, String fileName) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$fileName');
  // Prepend UTF-8 BOM so Microsoft Excel renders ₹ correctly.
  final bytes = <int>[0xEF, 0xBB, 0xBF, ...utf8.encode(csvContent)];
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'text/csv', name: fileName)],
      subject: 'SabkeSath Orders Export',
    ),
  );
  return 'Export ready';
}
