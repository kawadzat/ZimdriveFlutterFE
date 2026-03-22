import 'dart:convert';

import '../core/api_client.dart';
import '../core/api_response.dart';

enum UserType { passenger, driver }

class LoginResult {
  LoginResult({
    required this.role,
    required this.raw,
    this.token,
    this.userId,
  });

  /// Uppercase role name like `DRIVER` / `PASSENGER` when available.
  final String? role;

  /// Full decoded response (best-effort), useful for future fields like token.
  final Object? raw;

  /// JWT or access token when backend returns it.
  final String? token;

  /// User/driver ID when backend returns it (for APIs like /driver/vehicles?driverId=X).
  final int? userId;
}

class SignUpRequest {
  SignUpRequest({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.password,
    required this.userType,
  });

  final String firstName;
  final String lastName;
  final String email;
  final String password;
  final UserType userType;

  Map<String, dynamic> toJson() => {
        'firstName': firstName,
        'lastName': lastName,
        'email': email,
        'password': password,
        'userType': userType == UserType.driver ? 'DRIVER' : 'PASSENGER',
      };
}

class AuthApi {
  AuthApi({required this.baseUrl});

  final String baseUrl;

  String? _extractRole(Object? decoded) {
    if (decoded is! Map) return null;

    String? fromValue(Object? value) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
      return null;
    }

    Object? dig(Map map, List<String> path) {
      Object? cur = map;
      for (final key in path) {
        if (cur is Map && cur.containsKey(key)) {
          cur = cur[key];
        } else {
          return null;
        }
      }
      return cur;
    }

    // Common shapes we may get back from Spring Boot responses.
    final candidates = <Object?>[
      decoded['role'],
      decoded['userType'],
      dig(decoded, ['data', 'role']),
      dig(decoded, ['data', 'userType']),
      dig(decoded, ['data', 'user', 'role']),
      dig(decoded, ['data', 'user', 'userType']),
      dig(decoded, ['data', 'user', 'role', 'name']),
      dig(decoded, ['data', 'user', 'roles']),
      dig(decoded, ['data', 'user', 'userRoles']),
      dig(decoded, ['data', 'user', 'authorities']),
      dig(decoded, ['data', 'roles']),
    ];

    for (final c in candidates) {
      final direct = fromValue(c);
      if (direct != null) return direct.toUpperCase();

      if (c is Map) {
        final name = fromValue(c['name']) ?? fromValue(c['role']) ?? fromValue(c['userType']);
        if (name != null) return name.toUpperCase();
      }

      if (c is List && c.isNotEmpty) {
        // Try list of strings or list of objects with name.
        for (final item in c) {
          final itemStr = fromValue(item);
          if (itemStr != null) return itemStr.toUpperCase();
          if (item is Map) {
            final name = fromValue(item['name']) ?? fromValue(item['role']) ?? fromValue(item['authority']);
            if (name != null) return name.toUpperCase();
          }
        }
      }
    }

    return null;
  }

  String? _extractToken(Object? decoded) {
    if (decoded is! Map) return null;
    Object? dig(Map map, List<String> path) {
      Object? cur = map;
      for (final key in path) {
        if (cur is Map && cur.containsKey(key)) cur = cur[key];
        else return null;
      }
      return cur;
    }
    final v = decoded['token'] ?? decoded['accessToken'] ?? decoded['access_token'] ??
        decoded['jwt'] ?? decoded['refresh_token'] ??
        dig(decoded, ['data', 'token']) ?? dig(decoded, ['data', 'refresh_token']) ??
        dig(decoded, ['data', 'accessToken']) ?? dig(decoded, ['data', 'access_token']) ??
        dig(decoded, ['data', 'user', 'token']);
    return v is String && v.isNotEmpty ? v : null;
  }

  int? _extractUserId(Object? decoded) {
    if (decoded is! Map) return null;
    Object? dig(Map map, List<String> path) {
      Object? cur = map;
      for (final key in path) {
        if (cur is Map && cur.containsKey(key)) cur = cur[key];
        else return null;
      }
      return cur;
    }
    final v = decoded['userId'] ?? decoded['id'] ?? decoded['driverId'] ??
        dig(decoded, ['data', 'userId']) ?? dig(decoded, ['data', 'id']) ??
        dig(decoded, ['data', 'user', 'id']) ?? dig(decoded, ['data', 'user', 'userId']);
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/user/login');
    ApiResponse response;
    try {
      response = await apiPost(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: {'email': email.trim(), 'password': password},
      );
    } catch (e) {
      throw Exception(
        'Cannot reach server at $baseUrl. Check backend is running and URL is correct. $e',
      );
    }

    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return LoginResult(
        role: _extractRole(decoded),
        raw: decoded,
        token: _extractToken(decoded),
        userId: _extractUserId(decoded),
      );
    }

    String message = response.statusCode == 401
        ? 'Invalid email or password'
        : 'Login failed (${response.statusCode})';
    if (decoded is Map) {
      message = _extractErrorMessage(decoded) ?? message;
    }
    throw Exception(message);
  }

  Future<void> signUp(SignUpRequest request) async {
    final uri = Uri.parse('$baseUrl/user/signUp');
    final body = request.toJson();
    final response = await apiPost(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: body,
    );

    if (response.statusCode >= 200 && response.statusCode < 300) return;

    String message = 'Sign up failed (${response.statusCode})';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        message = _extractErrorMessage(decoded) ?? message;
      }
    } catch (_) {}
    throw Exception(message);
  }

  /// Extract human-readable error from common Spring Boot / API error shapes.
  String? _extractErrorMessage(Map<dynamic, dynamic> decoded) {
    // Direct message
    final msg = decoded['message'];
    if (msg is String && msg.isNotEmpty) return msg;

    // Nested message
    final data = decoded['data'];
    if (data is Map && data['message'] is String) return data['message'] as String;

    // Spring validation: fieldErrors
    final fieldErrors = decoded['fieldErrors'];
    if (fieldErrors is List && fieldErrors.isNotEmpty) {
      final parts = <String>[];
      for (final e in fieldErrors) {
        if (e is Map) {
          final f = e['field'] ?? e['fieldName'];
          final m = e['message'] ?? e['defaultMessage'];
          if (f != null && m != null) parts.add('$f: $m');
        }
      }
      if (parts.isNotEmpty) return parts.join('; ');
    }

    // errors array or map
    final errors = decoded['errors'];
    if (errors is List && errors.isNotEmpty) {
      return errors.map((e) => e.toString()).join('; ');
    }
    if (errors is Map && errors.isNotEmpty) {
      return errors.values.map((v) => v.toString()).join('; ');
    }

    return decoded['error'] is String ? decoded['error'] as String : null;
  }
}

