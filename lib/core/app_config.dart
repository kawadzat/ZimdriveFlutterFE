/// Global app configuration.
/// Edit values here; run `dart run tool/sync_google_api_key.dart` to sync Google API key to platform files.

/// Backend API base URL (override with --dart-define=API_BASE_URL=... at build time).
const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8080',
);

/// Google Maps API key for maps and geocoding.
const String googleMapsApiKey = 'AIzaSyBRZHBUpvl9mUycghqBfL0n2-k9CKf0Fuc';

/// App display name.
const String appName = 'ZimDrive';

/// Database name for backend (e.g. Spring Boot application.properties).
const String databaseName = 'zimdrive';
