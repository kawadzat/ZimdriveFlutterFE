import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../core/api_client.dart';

/// Vehicle approval status.
enum VehicleStatus {
  pendingApproval,
  approved,
  rejected;

  static VehicleStatus fromString(String? value) {
    if (value == null || value.isEmpty) return VehicleStatus.pendingApproval;
    final v = value.toUpperCase().replaceAll('-', '_');
    switch (v) {
      case 'PENDING_APPROVAL':
        return VehicleStatus.pendingApproval;
      case 'APPROVED':
        return VehicleStatus.approved;
      case 'REJECTED':
        return VehicleStatus.rejected;
      default:
        return VehicleStatus.pendingApproval;
    }
  }

  String get displayText {
    switch (this) {
      case VehicleStatus.pendingApproval:
        return 'Waiting for approval by Sysadmin';
      case VehicleStatus.approved:
        return 'Approved';
      case VehicleStatus.rejected:
        return 'Rejected';
    }
  }
}

/// Status counts and vehicle list from GET /driver/vehicle/status.
class VehicleStatusResponse {
  VehicleStatusResponse({
    required this.pending,
    required this.approved,
    required this.rejected,
    required this.vehicles,
  });

  final int pending;
  final int approved;
  final int rejected;
  final List<VehicleResponse> vehicles;
}

/// Response model for a vehicle (ride) added by a driver.
/// One driver can have many vehicles (one-to-many).
class VehicleResponse {
  VehicleResponse({
    required this.id,
    required this.carName,
    required this.yearOfManufacture,
    required this.registrationNumber,
    this.driverId,
    this.make,
    this.model,
    this.color,
    this.status = VehicleStatus.pendingApproval,
  });

  final int id;
  final String carName;
  final int yearOfManufacture;
  final String registrationNumber;
  final int? driverId;
  final String? make;
  final String? model;
  final String? color;
  final VehicleStatus status;

  factory VehicleResponse.fromJson(Map<String, dynamic> json) {
    final make = json['make'] as String? ?? '';
    final model = json['model'] as String? ?? '';
    final carName = json['carName'] as String? ??
        (make.isNotEmpty && model.isNotEmpty ? '$make $model' : null) ??
        '';
    return VehicleResponse(
      id: json['id'] as int,
      carName: carName,
      yearOfManufacture: json['yearOfManufacture'] as int? ?? 0,
      registrationNumber: json['registrationNumber'] as String? ?? '',
      driverId: json['driverId'] as int?,
      make: make.isNotEmpty ? make : null,
      model: model.isNotEmpty ? model : null,
      color: json['color'] as String?,
      status: VehicleStatus.fromString(
        (json['status'] ?? json['vehicleStatus'] ?? json['approvalStatus'])?.toString(),
      ),
    );
  }
}

/// API for driver vehicles (rides).
/// One driver has many vehicles - one-to-many relationship.
class VehicleApi {
  VehicleApi({
    required this.baseUrl,
    this.authToken,
  });

  final String baseUrl;
  final String? authToken;

  Map<String, String> get _headers {
    final headers = <String, String>{};
    if (authToken != null && authToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $authToken';
    }
    return headers;
  }

  /// Add a vehicle for the current driver.
  /// Driver is resolved from Authorization: Bearer <token>.
  /// Schema: make, model, yearOfManufacture, registrationNumber, color (optional).
  /// No driverId in request; token identifies the driver.
  /// [carImages] is optional; when provided, uses multipart/form-data.
  Future<VehicleResponse> addVehicle({
    required String make,
    required String model,
    required int yearOfManufacture,
    required String registrationNumber,
    String? color,
    List<XFile> carImages = const [],
  }) async {
    final uri = Uri.parse('$baseUrl/driver/vehicle/create');

    final Map<String, dynamic> payload = {
      'make': make.trim(),
      'model': model.trim(),
      'yearOfManufacture': yearOfManufacture,
      'registrationNumber': registrationNumber.trim(),
    };
    if (color != null && color.trim().isNotEmpty) {
      payload['color'] = color.trim();
    }

    if (carImages.isEmpty) {
      final headers = {'Content-Type': 'application/json', ..._headers};
      final apiResponse = await apiPost(
        uri,
        headers: headers,
        body: payload,
      );
      return _handleAddVehicleResponse(apiResponse.statusCode, apiResponse.body);
    } else {
      final request = http.MultipartRequest('POST', uri);
      request.headers.addAll(_headers);
      request.fields['make'] = make.trim();
      request.fields['model'] = model.trim();
      request.fields['yearOfManufacture'] = yearOfManufacture.toString();
      request.fields['registrationNumber'] = registrationNumber.trim();
      if (color != null && color.trim().isNotEmpty) {
        request.fields['color'] = color.trim();
      }
      for (var i = 0; i < carImages.length; i++) {
        final bytes = await carImages[i].readAsBytes();
        request.files.add(http.MultipartFile.fromBytes(
          'images',
          bytes,
          filename: 'car_$i.jpg',
        ));
      }
      final streamed = await request.send();
      final response = await http.Response.fromStream(streamed);
      return _handleAddVehicleResponse(response.statusCode, response.body);
    }
  }

  VehicleResponse _handleAddVehicleResponse(int statusCode, String body) {
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      decoded = null;
    }

    if (statusCode >= 200 && statusCode < 300) {
      final data = decoded is Map ? decoded['data'] : decoded;
      final vehicle = data is Map ? data['vehicle'] ?? data : decoded;
      if (vehicle is Map) {
        return VehicleResponse.fromJson(
          Map<String, dynamic>.from(vehicle),
        );
      }
      throw Exception('Unexpected response format');
    }

    String message = 'Failed to add vehicle ($statusCode)';
    if (decoded is Map && decoded['message'] is String) {
      message = decoded['message'] as String;
    }
    throw Exception(message);
  }

  /// GET /driver/vehicle/status (authenticated).
  /// Returns counts (pending, approved, rejected) and vehicles list.
  /// [statusFilter] optional: 'pending' | 'approved' | 'rejected' — filters
  /// vehicles only; counts/summaryByEnum still use all vehicles.
  Future<VehicleStatusResponse> getVehicleStatus({String? statusFilter}) async {
    var uri = Uri.parse('$baseUrl/driver/vehicle/status');
    if (statusFilter != null && statusFilter.isNotEmpty) {
      uri = uri.replace(queryParameters: {'status': statusFilter});
    }
    final apiResponse = await apiGet(uri, headers: _headers);

    Object? decoded;
    try {
      decoded = jsonDecode(apiResponse.body);
    } catch (_) {
      decoded = null;
    }

    if (apiResponse.statusCode >= 200 && apiResponse.statusCode < 300) {
      final data = decoded is Map ? decoded['data'] : decoded;
      if (data is Map) {
        final counts = data['counts'] is Map ? data['counts'] as Map : <String, dynamic>{};
        final summaryByEnum = data['summaryByEnum'] is Map
            ? data['summaryByEnum'] as Map
            : <String, dynamic>{};
        final vehiclesRaw = data['vehicles'];
        final list = vehiclesRaw is List
            ? vehiclesRaw
                .whereType<Map>()
                .map((e) => VehicleResponse.fromJson(Map<String, dynamic>.from(e)))
                .toList()
            : <VehicleResponse>[];

        int getCount(String short, String full) =>
            (counts[short] ?? counts[full] ?? summaryByEnum[full]) as int? ?? 0;

        return VehicleStatusResponse(
          pending: getCount('pending', 'PENDING_APPROVAL'),
          approved: getCount('approved', 'APPROVED'),
          rejected: getCount('rejected', 'REJECTED'),
          vehicles: list,
        );
      }
      return VehicleStatusResponse(
        pending: 0,
        approved: 0,
        rejected: 0,
        vehicles: [],
      );
    }

    String message = 'Failed to fetch vehicle status (${apiResponse.statusCode})';
    if (decoded is Map && decoded['message'] is String) {
      message = decoded['message'] as String;
    }
    throw Exception(message);
  }

  /// Fetch all vehicles for the current driver.
  /// Uses GET /driver/vehicle/status under the hood.
  Future<List<VehicleResponse>> getMyVehicles({int? driverId}) async {
    final status = await getVehicleStatus();
    return status.vehicles;
  }
}
