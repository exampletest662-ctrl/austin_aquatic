import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_config.dart';

class AuthService {
  AuthService._();

  static final SupabaseClient _client = SupabaseConfig.client;

  // Login
  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );

    final user = response.user;

    if (user == null) {
      throw Exception('Login failed. Please try again.');
    }

    try {
      final profile = await _getProfile(user.id);

      if (profile['is_active'] != true) {
        await _client.auth.signOut();
        throw Exception('Your account is inactive. Please contact the owner.');
      }

      return profile;
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST116') {
        await _client.auth.signOut();
        throw Exception('User profile not found. Please contact the owner.');
      }

      // Keep the session for temporary database errors.
      rethrow;
    }
  }

  // Restore session when app opens.
  static Future<Map<String, dynamic>?> restoreSession() async {
    final session = _client.auth.currentSession;

    if (session == null) {
      return null;
    }

    try {
      final profile = await _getProfile(session.user.id);

      if (profile['is_active'] != true) {
        await _client.auth.signOut();
        return null;
      }

      return profile;
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST116') {
        await _client.auth.signOut();
        return null;
      }

      // Temporary database errors should not log out the user.
      rethrow;
    }
  }

  // Fetch profile.
  static Future<Map<String, dynamic>> _getProfile(String userId) async {
    return await _client
        .from('profiles')
        .select('id, full_name, role, is_active')
        .eq('id', userId)
        .single();
  }

  // Logout.
  static Future<void> logout() async {
    await _client.auth.signOut();
  }

  // Authentication status.
  static bool get isLoggedIn => _client.auth.currentSession != null;

  // Authentication state changes.
  static Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;
}
