/// Simple in-memory store for auth token and user/driver ID.
/// Set after login, cleared on logout. Used by API clients for authenticated requests.
class AuthStore {
  AuthStore._();
  static final AuthStore _instance = AuthStore._();
  static AuthStore get instance => _instance;

  String? _token;
  int? _userId;

  String? get token => _token;
  int? get userId => _userId;
  bool get isLoggedIn => _token != null || _userId != null;

  void setAuth({String? token, int? userId}) {
    _token = token;
    _userId = userId;
  }

  void clear() {
    _token = null;
    _userId = null;
  }
}
