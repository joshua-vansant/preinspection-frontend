import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../config/api_config.dart';

class ExportService {
  /// Fetches the inspection CSV from the backend and writes it to a temp file.
  ///
  /// Scope is decided server-side by the caller's role: admins receive their
  /// whole organization, drivers receive only their own inspections.
  /// [start] and [end] optionally constrain the export to an inclusive date range.
  static Future<File> fetchInspectionsCsv({
    required String token,
    DateTime? start,
    DateTime? end,
  }) async {
    final params = <String, String>{};
    if (start != null) params['start'] = _fmtDate(start);
    if (end != null) params['end'] = _fmtDate(end);

    final uri = Uri.parse('${ApiConfig.baseUrl}/inspections/export')
        .replace(queryParameters: params.isEmpty ? null : params);

    final response = await http.get(
      uri,
      headers: ApiConfig.headers(token: token),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Failed to export inspections: ${response.statusCode} ${response.body}',
      );
    }

    final filename =
        _filenameFromHeaders(response.headers) ?? 'inspections_export.csv';

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(response.bodyBytes);
    return file;
  }

  /// Opens the platform share sheet for a previously fetched CSV file.
  static Future<void> shareCsv(File file) async {
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/csv')],
      subject: 'Inspection Export',
      text: 'Inspection export attached.',
    );
  }

  static String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static String? _filenameFromHeaders(Map<String, String> headers) {
    final cd = headers['content-disposition'];
    if (cd == null) return null;
    final match = RegExp(r'filename="?([^"]+)"?').firstMatch(cd);
    return match?.group(1);
  }
}
