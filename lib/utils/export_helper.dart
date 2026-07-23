import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/export_service.dart';
import 'ui_helpers.dart';

/// Presents export options and runs the CSV export.
///
/// The backend scopes the data by role, so this same flow serves both admins
/// (organization-wide) and drivers (their own inspections only).
class ExportHelper {
  static Future<void> show(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final token = auth.token;
    if (token == null) {
      UIHelpers.showError(context, 'Not authenticated');
      return;
    }

    final scopeLabel = auth.isAdmin
        ? 'All organization inspections'
        : 'Your inspections';

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Text(
                  'Export Inspections',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  '$scopeLabel will be exported to a CSV file you can share or save.',
                  style: Theme.of(sheetContext).textTheme.bodySmall,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.list_alt),
                title: const Text('Export all'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _runExport(context, token);
                },
              ),
              ListTile(
                leading: const Icon(Icons.date_range),
                title: const Text('Choose date range'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  final range = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (range == null) return;
                  if (!context.mounted) return;
                  _runExport(
                    context,
                    token,
                    start: range.start,
                    end: range.end,
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  static Future<void> _runExport(
    BuildContext context,
    String token, {
    DateTime? start,
    DateTime? end,
  }) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    // Fetch the file, dismissing the loading dialog exactly once regardless of
    // outcome, so a later share failure can't pop the underlying screen.
    File file;
    try {
      file = await ExportService.fetchInspectionsCsv(
        token: token,
        start: start,
        end: end,
      );
    } catch (e) {
      if (!context.mounted) return;
      Navigator.pop(context); // dismiss loading
      UIHelpers.showError(context, 'Export failed: $e');
      return;
    }

    if (!context.mounted) return;
    Navigator.pop(context); // dismiss loading before opening the share sheet

    try {
      await ExportService.shareCsv(file);
    } catch (e) {
      if (!context.mounted) return;
      UIHelpers.showError(context, 'Export failed: $e');
    }
  }
}
