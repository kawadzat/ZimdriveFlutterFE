import 'dart:convert';

import '../core/api_client.dart';
import '../driver/vehicle_api.dart';

/// API for sysadmin vehicle approval actions.
class SysadminVehicleApi {
  SysadminVehicleApi({
    required this.baseUrl,
    required this.authToken,
  });

  final String baseUrl;
  final String authToken;

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $authToken',
      };

  /// List all vehicles with PENDING_APPROVAL status.
  Future<List<VehicleResponse>> getPendingVehicles() async {
    final uri = Uri.parse('$baseUrl/driver/vehicles/pending');
    final response = await apiGet(uri, headers: _headers);

    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = decoded is Map ? decoded['data'] : decoded;
      final list = data is Map
          ? data['vehicles'] ?? data['content'] ?? data['pending']
          : decoded;
      if (list is List) {
        return list
            .whereType<Map>()
            .map((e) => VehicleResponse.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      return [];
    }

    String message = 'Failed to fetch pending vehicles (${response.statusCode})';
    if (decoded is Map && decoded['message'] is String) {
      message = decoded['message'] as String;
    }
    throw Exception(message);
  }

  /// Approve a vehicle. Sets status to APPROVED.
  Future<void> approveVehicle(int vehicleId) async {
    final uri = Uri.parse('$baseUrl/driver/vehicles/$vehicleId/approve');
    final response = await apiPatch(uri, headers: _headers);

    if (response.statusCode >= 200 && response.statusCode < 300) return;

    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }
    String message = 'Failed to approve vehicle (${response.statusCode})';
    if (decoded is Map && decoded['message'] is String) {
      message = decoded['message'] as String;
    }
    throw Exception(message);
  }

  /// Reject a vehicle. Sets status to REJECTED.
  Future<void> rejectVehicle(int vehicleId) async {
    final uri = Uri.parse('$baseUrl/driver/vehicles/$vehicleId/reject');
    final response = await apiPatch(uri, headers: _headers);

    if (response.statusCode >= 200 && response.statusCode < 300) return;

    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }
    String message = 'Failed to reject vehicle (${response.statusCode})';
    if (decoded is Map && decoded['message'] is String) {
      message = decoded['message'] as String;
    }
    throw Exception(message);
  }
}
