import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import '../providers/inspection_history_provider.dart';
import '../utils/date_time_utils.dart';
import '../utils/ui_helpers.dart';
import 'inspection_form_screen.dart';

class InspectionDetailScreen extends StatefulWidget {
  final int inspectionId;
  const InspectionDetailScreen({super.key, required this.inspectionId});

  @override
  State<InspectionDetailScreen> createState() => _InspectionDetailScreenState();
}

class _InspectionDetailScreenState extends State<InspectionDetailScreen> {
  Map<String, dynamic>? _inspection;
  bool _isFetching = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fetchInspectionIfNeeded();
  }

  void _fetchInspectionIfNeeded() async {
    final historyProvider = context.read<InspectionHistoryProvider>();

    // Check if we already have this inspection
    final existing = historyProvider.history.firstWhere(
      (i) => i['id'] == widget.inspectionId,
      orElse: () => {},
    );

    if (existing.isEmpty || existing['template'] == null) {
      setState(() => _isFetching = true);

      try {
        final full = await historyProvider.fetchFullInspection(
          widget.inspectionId,
        );
        if (!mounted) return;

        setState(() {
          _inspection = full;
          _isFetching = false;
          debugPrint('DEBUG: _inspection updated: $_inspection');
        });
      } catch (e) {
        if (!mounted) return;
        setState(() => _isFetching = false);
        UIHelpers.showError(context, 'Error fetching inspection: $e');
      }
    } else {
      _inspection = existing;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isFetching || _inspection == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final inspection = _inspection!;
    final templateItems =
        (inspection['template']?['items'] as List<dynamic>? ?? [])
            .cast<Map<String, dynamic>>();

    String getItemName(String id) {
      final item = templateItems.firstWhere(
        (i) => i['id'].toString() == id,
        orElse: () => {'name': id},
      );
      return item['name']?.toString() ?? id;
    }

    final results = inspection['results'] as Map<String, dynamic>? ?? {};
    final photos = (inspection['photos'] as List?) ?? [];
    final createdAt = parseUtcToLocal(
      inspection['created_at'] ?? DateTime.now().toIso8601String(),
      asDateTime: true,
    );
    final formattedDate = DateFormat('MMM d, yyyy - h:mm a').format(createdAt);
    final editable = DateTime.now().difference(createdAt).inMinutes <= 30;
    final fuelLevel = inspection['fuel_level'] != null
        ? ((inspection['fuel_level'] as num) * 100).round()
        : 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Inspection #${inspection['id']} (${inspection['type'] ?? "N/A"})',
        ),
        actions: [
          if (editable)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () async {
                final token = context.read<AuthProvider>().token;
                if (token == null) return;

                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) =>
                      const Center(child: CircularProgressIndicator()),
                );

                try {
                  final fullInspection = await context
                      .read<InspectionHistoryProvider>()
                      .fetchFullInspection(inspection['id']);
                  if (!mounted) return;
                  Navigator.pop(context);

                  final template =
                      fullInspection['template'] as Map<String, dynamic>?;

                  if (template == null || template.isEmpty) {
                    UIHelpers.showError(
                      context,
                      'Template data is missing. Cannot edit.',
                    );
                    return;
                  }

                  if (!mounted) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => InspectionFormScreen(
                        inspection: fullInspection,
                        editMode: true,
                      ),
                    ),
                  );
                } catch (e) {
                  if (!mounted) return;
                  Navigator.pop(context);
                  UIHelpers.showError(context, 'Error fetching inspection: $e');
                }
              },
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            _infoRow('Vehicle', _vehicleLabel(inspection)),
            _infoRow(
              'Template',
              inspection['template']?['name']?.toString() ?? "N/A",
            ),
            _infoRow('Date', formattedDate),
            const SizedBox(height: 16),
            Card(
  color: Theme.of(context).brightness == Brightness.dark
      ? Colors.blueGrey.shade800 // darker background in dark mode
      : Colors.blue.shade50,     // original light mode background
  elevation: 2,
  child: ListTile(
    leading: Icon(
      Icons.speed,
      color: Colors.blue, // keep the icon color
    ),
    title: Text(
      'Start Mileage',
      style: TextStyle(
        fontWeight: FontWeight.bold,
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white // readable in dark mode
            : Colors.blue.shade800,
      ),
    ),
    trailing: Text(
      inspection['start_mileage']?.toString() ?? "N/A",
      style: TextStyle(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white
            : Colors.blue.shade800,
      ),
    ),
  ),
),


            const SizedBox(height: 8),
            Card(
  color: Theme.of(context).brightness == Brightness.dark
      ? Colors.blueGrey.shade800 // darker background in dark mode
      : Colors.blue.shade50,     // original light mode background
  elevation: 2,
  child: ListTile(
    leading: Icon(
      Icons.speed,
      color: Colors.blue, // keep the icon color
    ),
    title: Text(
      'Fuel Level',
      style: TextStyle(
        fontWeight: FontWeight.bold,
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white 
            : Colors.green.shade800,
      ),
    ),
    trailing: Text(
      inspection['fuel_level'] != null ? '$fuelLevel%' : "N/A",
      style: TextStyle(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white
            : Colors.green.shade800,
      ),
    ),
  ),
),


            const SizedBox(height: 16),
            Text(
              'Results:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Theme.of(context).textTheme.titleMedium?.color,
              ),
            ),

            const SizedBox(height: 4),
                  ...results.entries.map((e) {
                    final entryValue = e.value;
                    String displayKey;
                    String displayValue;
                    if (entryValue is Map) {
                      displayKey = entryValue['name']?.toString() ??
                          getItemName(e.key.toString());
                      displayValue = entryValue['answer']?.toString() ?? "N/A";
                    } else {
                      displayKey = getItemName(e.key.toString());
                      displayValue = entryValue?.toString() ?? "N/A";
                    }
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        title: Text(
                          displayKey,
                          style: TextStyle(
                            color:
                                Theme.of(context).textTheme.bodyMedium?.color,
                          ),
                        ),
                        trailing: Text(
                          displayValue,
                          style: TextStyle(
                            color:
                                Theme.of(context).textTheme.bodyMedium?.color,
                          ),
                        ),
                      ),
                    );
                  }),
                  if (photos.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Photos:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Theme.of(context).textTheme.titleMedium?.color,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: photos.map<Widget>((p) {
                        final photo = Map<String, dynamic>.from(p as Map);
                        final url =
                            (photo['url'] ?? photo['photo_url'])?.toString() ??
                                '';
                        final itemId =
                            photo['inspection_item_id']?.toString();
                        final label =
                            itemId != null ? getItemName(itemId) : '';
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              onTap:
                                  url.isEmpty ? null : () => _showFullImage(url),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: url.isEmpty
                                    ? _thumbPlaceholder(context)
                                    : Image.network(
                                        url,
                                        width: 100,
                                        height: 100,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            _thumbPlaceholder(context),
                                      ),
                              ),
                            ),
                            if (label.isNotEmpty)
                              SizedBox(
                                width: 100,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    label,
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                          ],
                        );
                      }).toList(),
                    ),
                  ],
            if (inspection['notes'] != null &&
                (inspection['notes'] as String).isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Notes:',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Theme.of(context).textTheme.titleMedium?.color,
                ),
              ),

              Text(inspection['notes']),
            ],
          ],
        ),
      ),
    );
  }

  Widget _thumbPlaceholder(BuildContext context) {
    return Container(
      width: 100,
      height: 100,
      color: Theme.of(context).dividerColor.withOpacity(0.2),
      child: const Icon(Icons.broken_image),
    );
  }

  void _showFullImage(String url) {
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(
              child: Center(
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Icon(Icons.broken_image, color: Colors.white),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(dialogContext),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).textTheme.bodyMedium?.color,
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  String _vehicleLabel(Map<String, dynamic> inspection) {
    final vehicle = inspection['vehicle'];
    if (vehicle is Map) {
      final name = [vehicle['year'], vehicle['make'], vehicle['model']]
          .where((p) => p != null && p.toString().trim().isNotEmpty)
          .join(' ');
      final number = vehicle['number']?.toString() ?? '';
      final plate = vehicle['license_plate']?.toString() ?? '';
      final base = name.isNotEmpty
          ? name
          : (number.isNotEmpty
              ? 'Unit $number'
              : 'Vehicle ${vehicle['id'] ?? inspection['vehicle_id']}');
      return plate.isNotEmpty ? '$base ($plate)' : base;
    }
    return inspection['vehicle_id'] != null
        ? 'Vehicle ${inspection['vehicle_id']}'
        : 'N/A';
  }
}
