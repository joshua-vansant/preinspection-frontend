import 'dart:io';
import 'package:flutter/material.dart';
import '../services/inspection_service.dart';
import '../services/inspection_photo_service.dart';
import '../utils/ui_helpers.dart';
import 'auth_provider.dart';

class InspectionProvider extends ChangeNotifier {
  final AuthProvider authProvider;

  InspectionProvider({required this.authProvider});

  Map<String, dynamic> _currentInspection = {};
  List<Map<String, dynamic>> _inspectionPhotos = [];
  // Locally captured photos, keyed by template item id. Not uploaded until the
  // inspection is submitted, so abandoned inspections cost nothing to store.
  final Map<int, File> _pendingPhotos = {};
  bool _isSubmitting = false;
  String _error = '';
  int? _inspectionId;
  int? get inspectionId => _inspectionId;

  Map<String, dynamic> get currentInspection => _currentInspection;
  List<Map<String, dynamic>> get inspectionPhotos => _inspectionPhotos;
  Map<int, File> get pendingPhotos => _pendingPhotos;
  bool get isSubmitting => _isSubmitting;
  String get error => _error;

  // -------------------------
  // Pending (not-yet-uploaded) photo management — one per template item
  // -------------------------
  void setPendingPhoto(int itemId, File file) {
    _pendingPhotos[itemId] = file; // replaces any existing capture for this item
    notifyListeners();
  }

  void removePendingPhoto(int itemId) {
    if (_pendingPhotos.remove(itemId) != null) notifyListeners();
  }

  // Uploads all locally captured photos to a finalized inspection. Photo
  // failures are non-fatal — the inspection itself is already saved.
  Future<void> _uploadPendingPhotos(String token, int inspectionId) async {
    for (final entry in _pendingPhotos.entries) {
      try {
        await InspectionPhotoService.uploadPhoto(
          inspectionId: inspectionId,
          token: token,
          photoFile: entry.value,
          inspectionItemId: entry.key,
        );
      } catch (e) {
        debugPrint('DEBUG: Failed to upload photo for item ${entry.key}: $e');
      }
    }
  }

  // -------------------------
  // Start a new inspection draft
  // -------------------------
  Future<void> startInspection({
    required int vehicleId,
    required String type,
    Map<String, dynamic>? initialData,
    int? templateId,
    Map<String, dynamic>? template,
    Map<String, dynamic>? selectedVehicle,
  }) async {
    // If an inspection is lingering, clear it out before proceeding
    if (_inspectionId != null || _currentInspection.isNotEmpty) {
      debugPrint(
        "DEBUG: ⚠️ Found leftover inspection ($_inspectionId) — resetting before new start",
      );
      resetInspection();
    }

    // Build new inspection data AFTER any reset
    _currentInspection = {
      'vehicle_id': vehicleId,
      'type': type,
      'template_id': templateId ?? template?['id'],
      'start_mileage': null,
      'end_mileage': null,
      'fuel_level': 0.0,
      'fuel_notes': null,
      'odometer_verified': false,
      'results': {
        for (var item in template?['items'] ?? []) item['id'].toString(): "no",
      },
      'notes': null,
      'template_name': template?['name'] ?? 'Unknown',
      'template_items': template?['items'] ?? [],
      'org_id': authProvider.org?['id'] ?? selectedVehicle?['org_id'],
      if (initialData != null) ...initialData,
    };

    // Show any already-uploaded photos when editing an existing inspection.
    _inspectionPhotos = List<Map<String, dynamic>>.from(
      (initialData?['photos'] as List?) ?? [],
    );
    _pendingPhotos.clear();
    _error = '';
    notifyListeners();

    // Normal backend draft creation
    if (initialData == null) {
      final token = authProvider.token;
      if (token == null) {
        _error = 'Authentication token not available';
        notifyListeners();
        return;
      }

      final response = await InspectionService.startInspection(
        token: token,
        vehicleId: vehicleId,
        type: type,
        orgId: _currentInspection['org_id'],
        templateId: _currentInspection['template_id'],
      );

      debugPrint('DEBUG: startInspection response = $response');

      if (response.containsKey('inspection_id')) {
        _inspectionId = response['inspection_id'];

        // Merge data from server if needed
        if (response.containsKey('results')) {
          _currentInspection['results'] = response['results'];
        }
        if (response.containsKey('template_id')) {
          _currentInspection['template_id'] = response['template_id'];
        }
        // The backend decides pre vs post — adopt its authoritative value
        if (response['type'] != null) {
          _currentInspection['type'] = response['type'];
        }

        notifyListeners();
      } else {
        _error = 'Backend did not return an inspection ID';
        notifyListeners();
      }
    }
  }

  // -------------------------
  // Update a field in the inspection
  // -------------------------
  void updateField(String key, dynamic value) {
    _currentInspection[key] = value;
    notifyListeners();
  }

  // -------------------------
  // Internal submit wrapper
  // -------------------------
  Future<bool> _submit(Future<void> Function() action) async {
    _isSubmitting = true;
    _error = '';
    notifyListeners();

    try {
      await action();
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isSubmitting = false;
      final parsed = UIHelpers.parseError(e.toString());
      _error = parsed.isNotEmpty
          ? 'Failed to submit inspection: $parsed'
          : 'Failed to submit inspection';
      notifyListeners();
      return false;
    }
  }

  // -------------------------
  // Submit new inspection
  // -------------------------
  Future<bool> submitInspection() async {
    final token = authProvider.token;
    if (token == null) return false;

    return _submit(() async {
      // Ensure we have a valid draft first
      if (_inspectionId == null) {
        debugPrint(
          "DEBUG: ℹ️ No existing draft found — creating one before submit",
        );

        final startResponse = await InspectionService.startInspection(
          token: token,
          vehicleId: _currentInspection['vehicle_id'],
          type: _currentInspection['type'],
          orgId: _currentInspection['org_id'],
          templateId: _currentInspection['template_id'],
        );

        if (startResponse.containsKey('inspection_id')) {
          _inspectionId = startResponse['inspection_id'];
          debugPrint("DEBUG: ✅ Created new draft (ID: $_inspectionId)");
        } else {
          throw Exception('Failed to create draft before submission');
        }
      } else {
        debugPrint("DEBUG: ✅ Using existing draft (ID: $_inspectionId)");
      }


      // Submit finalized inspection
      final payload = {..._currentInspection, 'inspection_id': _inspectionId};

      debugPrint("DEBUG: 🚀 Submitting inspection payload: $payload");

      final response = await InspectionService.submitInspection(token, payload);

      // /submit returns the inspection via to_dict() (key "id"). Fall back to
      // older keys / the draft id we submitted (same record) for safety.
      final submittedId =
          (response['id'] ?? response['inspection_id'] ?? _inspectionId) as int?;

      if (submittedId != null) {
        debugPrint(
          "DEBUG: ✅ Inspection submitted successfully (ID: $submittedId)",
        );
        // Upload captured photos now that the inspection is finalized
        await _uploadPendingPhotos(token, submittedId);
      } else {
        debugPrint("DEBUG: ⚠️ Could not determine submitted inspection id");
      }

      // Reset state to prevent reusing the old inspection ID
      resetInspection();
    });
  }

  // -------------------------
  // Update existing inspection
  // -------------------------
  Future<bool> updateInspection(int inspectionId) async {
    final token = authProvider.token;
    if (token == null) return false;

    return _submit(() async {
      await InspectionService.updateInspection(
        inspectionId,
        token,
        _currentInspection,
      );
      _inspectionId = inspectionId;
      // Upload any newly captured photos for this inspection
      await _uploadPendingPhotos(token, inspectionId);
      _pendingPhotos.clear();
    });
  }

  // -------------------------
  // Reset inspection
  // -------------------------
  void resetInspection() {
    _currentInspection = {};
    _inspectionPhotos = [];
    _pendingPhotos.clear();
    _error = '';
    _isSubmitting = false;
    _inspectionId = null;
    notifyListeners();
  }
}
