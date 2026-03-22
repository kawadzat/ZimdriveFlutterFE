import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_response.dart';

/// Non-web implementation: uses standard http package (no credentials/cookies).
Future<ApiResponse> apiGet(Uri uri, {Map<String, String>? headers}) async {
  final response = await http.get(uri, headers: headers ?? {});
  return ApiResponse(response.statusCode, response.body);
}

Future<ApiResponse> apiPost(
  Uri uri, {
  Map<String, String>? headers,
  Object? body,
}) async {
  final response = await http.post(
    uri,
    headers: headers ?? {},
    body: body is String ? body : (body != null ? jsonEncode(body) : null),
  );
  return ApiResponse(response.statusCode, response.body);
}

Future<ApiResponse> apiPatch(Uri uri, {Map<String, String>? headers}) async {
  final response = await http.patch(uri, headers: headers ?? {});
  return ApiResponse(response.statusCode, response.body);
}
