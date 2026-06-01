import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../models/user_profile.dart';

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  static const _baseUrl = 'http://10.0.2.2:8000'; // Android emulator → host machine
  static const _storage = FlutterSecureStorage();

  static const _keyToken = 'access_token';
  static const _keyRefresh = 'refresh_token';
  static const _keyUserId = 'user_id';

  // ── Auth state ─────────────────────────────────────────────────────────────

  String? _accessToken;
  String? _userId;

  Future<void> loadStoredCredentials() async {
    _accessToken = await _storage.read(key: _keyToken);
    _userId = await _storage.read(key: _keyUserId);
  }

  bool get isLoggedIn => _accessToken != null;
  String? get userId => _userId;

  // ── Registration / Login ───────────────────────────────────────────────────

  Future<bool> register(String email, String password) async {
    final res = await _post('/auth/register', {'email': email, 'password': password});
    if (res == null) return false;
    await _storeCredentials(res);
    return true;
  }

  Future<bool> login(String email, String password) async {
    final res = await _post('/auth/login', {'email': email, 'password': password});
    if (res == null) return false;
    await _storeCredentials(res);
    return true;
  }

  Future<void> logout() async {
    _accessToken = null;
    _userId = null;
    await _storage.deleteAll();
  }

  Future<void> _storeCredentials(Map<String, dynamic> json) async {
    _accessToken = json['access_token'] as String?;
    _userId = json['user_id'] as String?;
    if (_accessToken != null) await _storage.write(key: _keyToken, value: _accessToken!);
    if (json['refresh_token'] != null) {
      await _storage.write(key: _keyRefresh, value: json['refresh_token'] as String);
    }
    if (_userId != null) await _storage.write(key: _keyUserId, value: _userId!);
  }

  // ── Profile sync ──────────────────────────────────────────────────────────

  /// Fire-and-forget: sends the user's health profile to the backend so the
  /// specialist's HRV assessment can be personalised.
  Future<void> sendProfile(UserProfile profile) async {
    if (_accessToken == null) return;
    try {
      await http
          .post(
            Uri.parse('$_baseUrl/profile'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_accessToken',
            },
            body: jsonEncode({
              'gender': profile.gender,
              'age': profile.age,
              'height_cm': profile.heightCm,
              'weight_kg': profile.weightKg,
              'smokes': profile.smokes,
              'alcohol': profile.alcohol,
              'low_activity': profile.lowActivity,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // offline or network error — profile will sync on next save
    }
  }

  // ── Pulse upload ───────────────────────────────────────────────────────────

  /// Fire-and-forget: does not throw; silently fails if offline or not logged in.
  Future<void> sendPulse({
    required int bpm,
    required String source,
    required DateTime recordedAt,
  }) async {
    if (_accessToken == null) return;
    try {
      await http
          .post(
            Uri.parse('$_baseUrl/pulse'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_accessToken',
            },
            body: jsonEncode({
              'bpm': bpm,
              'source': source,
              'recorded_at': recordedAt.toUtc().toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // offline or network error — ignore, local data is the source of truth
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>?> _post(String path, Map<String, dynamic> body) async {
    try {
      final res = await http
          .post(
            Uri.parse('$_baseUrl$path'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200 || res.statusCode == 201) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }
}
