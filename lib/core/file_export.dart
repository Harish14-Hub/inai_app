import 'dart:convert';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

import 'api_client.dart';

/// Downloads an authenticated file (PDF/CSV/PNG) and opens the share sheet
/// so the user can save / WhatsApp / mail it. Byte-based, so it also
/// works on web (no dart:io).
Future<void> downloadAndShare(
  String path, {
  Map<String, dynamic>? query,
  required String filename,
  String? mimeType,
}) async {
  final bytes = await ApiClient.instance.getBytes(path, query: query);
  await Share.shareXFiles(
    [XFile.fromData(bytes, name: filename, mimeType: mimeType)],
    subject: filename,
  );
}

/// Shares text content as a file (client-built CSV).
Future<void> shareTextFile(
  String content, {
  required String filename,
  String mimeType = 'text/csv',
}) async {
  await Share.shareXFiles(
    [
      XFile.fromData(
        Uint8List.fromList(utf8.encode(content)),
        name: filename,
        mimeType: mimeType,
      ),
    ],
    subject: filename,
  );
}

String csvCell(Object? value) {
  final text = value?.toString() ?? '';
  return RegExp(r'[",\n]').hasMatch(text)
      ? '"${text.replaceAll('"', '""')}"'
      : text;
}
