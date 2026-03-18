import 'dart:convert';

import 'package:http/http.dart' as http;

enum UserType { passenger, driver }

class LoginResult {
  LoginResult({required this.role, required this.raw});

  /// Uppercase role name like `DRIVER` / `PASSENGER` when available.
  final String? role;

  /// Full decoded response (best-effort), useful for future fields like token.
  final Object? raw;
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

  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/user/login');
    final response = await http.post(
      uri,
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );

    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return LoginResult(role: _extractRole(decoded), raw: decoded);
    }

    String message = 'Login failed (${response.statusCode})';
    if (decoded is Map && decoded['message'] is String) {
      message = decoded['message'] as String;
    }
    throw Exception(message);
  }

  Future<void> signUp(SignUpRequest request) async {
    final uri = Uri.parse('$baseUrl/user/signUp');
    final response = await http.post(
      uri,
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode(request.toJson()),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) return;

    String message = 'Sign up failed (${response.statusCode})';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['message'] is String) {
        message = decoded['message'] as String;
      }
    } catch (_) {}
    throw Exception(message);
  }
}

