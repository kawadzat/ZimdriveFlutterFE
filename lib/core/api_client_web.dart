import 'dart:convert';
import 'dart:js_util' as js_util;

// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

import 'api_response.dart';

/// Web implementation: uses fetch with credentials: include so cookies are sent.
Future<ApiResponse> apiGet(Uri uri, {Map<String, String>? headers}) async {

  final response = await html.window.fetch(
    uri.toString(),
    {
      'method': 'GET',
      'credentials': 'include',
      if (headers != null && headers.isNotEmpty) 'headers': headers,
    },
  );

  final body = await response.text();
  return ApiResponse(_getStatusCode(response), body);
}

Future<ApiResponse> apiPost(
  Uri uri, {
  Map<String, String>? headers,
  Object? body,
}) async {

  final bodyStr = body is String
      ? body
      : (body != null ? jsonEncode(body) : null);

  final response = await html.window.fetch(
    uri.toString(),
    {
      'method': 'POST',
      'credentials': 'include',
      if (headers != null && headers.isNotEmpty) 'headers': headers,
      if (bodyStr != null) 'body': bodyStr,
    },
  );

  final responseBody = await response.text();
  return ApiResponse(_getStatusCode(response), responseBody);
}

Future<ApiResponse> apiPatch(Uri uri, {Map<String, String>? headers}) async {
  final response = await html.window.fetch(
    uri.toString(),
    {
      'method': 'PATCH',
      'credentials': 'include',
      if (headers != null && headers.isNotEmpty) 'headers': headers,
    },
  );
  final body = await response.text();
  return ApiResponse(_getStatusCode(response), body);
}

int _getStatusCode(dynamic response) {
  try {
    final s = js_util.getProperty<int?>(response, 'status');
    if (s != null) return s;
  } catch (_) {}
  try {
    final sc = js_util.getProperty<int?>(response, 'statusCode');
    if (sc != null) return sc;
  } catch (_) {}
  return 0;
}
