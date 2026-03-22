import 'dart:convert';

import 'package:http/http.dart' as http;

class RideRequestResponse {
  RideRequestResponse({
    required this.id,
    required this.fromLocation,
    required this.toLocation,
    required this.status,
  });

  final int id;
  final String fromLocation;
  final String toLocation;
  final String status;

  factory RideRequestResponse.fromJson(Map<String, dynamic> json) {
    return RideRequestResponse(
      id: json['id'] as int,
      fromLocation: json['fromLocation'] as String? ?? '',
      toLocation: json['toLocation'] as String? ?? '',
      status: json['status'] as String? ?? 'REQUESTED',
    );
  }
}

class RideApi {
  RideApi({required this.baseUrl});

  final String baseUrl;

  Future<RideRequestResponse> requestRide({
    required String from,
    required String to,
  }) async {
    final uri = Uri.parse('$baseUrl/ride/request');
    final response = await http.post(
      uri,
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'from': from.trim(), 'to': to.trim()}),
    );

    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = decoded is Map ? decoded['data'] : null;
      final rideRequest = data is Map ? data['rideRequest'] : null;
      if (rideRequest is Map) {
        return RideRequestResponse.fromJson(
          Map<String, dynamic>.from(rideRequest),
        );
      }
      // Fallback if structure differs
      throw Exception('Unexpected response format');
    }

    String message = 'Ride request failed (${response.statusCode})';
    if (decoded is Map && decoded['message'] is String) {
      message = decoded['message'] as String;
    }
    throw Exception(message);
  }

  /// Set the passenger's offered price for a ride request.
  Future<void> setRidePrice({
    required int rideId,
    required num price,
  }) async {
    final uri = Uri.parse('$baseUrl/ride/$rideId/price');
    final response = await http.put(
      uri,
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'price': price}),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) return;

    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }
    String message = 'Failed to set price (${response.statusCode})';
    if (decoded is Map && decoded['message'] is String) {
      message = decoded['message'] as String;
    }
    throw Exception(message);
  }
}
