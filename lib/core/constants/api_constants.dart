// lib/core/constants/api_constants.dart

class ApiConstants {
  ApiConstants._();

  // Ganti ke localhost (10.0.2.2 untuk emulator Android)
  // Atau gunakan IP komputer Anda jika di device asli (misal: http://192.168.1.5:3000)
  static const String baseUrl = 'http://10.0.2.2:3000';

  // ── Auth ──────────────────────────────────
  static const String authRegister = '/auth/register';
  static const String authLogin    = '/auth/login';
  static const String authLogout   = '/auth/logout';
  static const String authRefresh  = '/auth/refresh-token';

  // ── Users ─────────────────────────────────
  static const String usersMe         = '/users/me';
  static const String usersMePassword = '/users/me/password';
  static const String usersMePhoto    = '/users/me/photo';

  // ── Todos ─────────────────────────────────
  static const String todos = '/todos';
  static String todoById(String id) => '/todos/$id';
  static String todoCover(String id) => '/todos/$id/cover';
}
