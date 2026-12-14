import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import 'models/user.dart';

/// Wraps `kv-api`'s auth surface. Every method here throws an [ApiException]
/// subtype on failure (mapped by [ApiClient]) — callers never see a
/// `DioException`.
class AuthRepository {
  AuthRepository(this._api);

  final ApiClient _api;

  Future<AuthResult> login({required String email, required String password}) async {
    final data = await _api.post('/auth/login', data: {'email': email, 'password': password});
    return AuthResult.fromJson((data as Map).cast<String, dynamic>());
  }

  Future<AuthResult> signup({
    required String name,
    required String email,
    required String password,
    required String phone,
    bool stallEvent = false,
    String? referralCode,
    String? referredByPhone,
  }) async {
    final data = await _api.post('/auth/signup', data: {
      'name': name,
      'email': email,
      'password': password,
      'phone': phone,
      if (stallEvent) 'stallEvent': true,
      if (referralCode != null) 'referralCode': referralCode,
      if (referredByPhone != null) 'referredByPhone': referredByPhone,
    });
    return AuthResult.fromJson((data as Map).cast<String, dynamic>());
  }

  /// Sends a 6-digit login code to the account's mobile number (WhatsApp).
  /// An unregistered number fails with a 404 whose message tells the user to sign up.
  Future<String> requestOtp(String phone) async {
    final data = await _api.post('/auth/otp/request', data: {'phone': phone});
    if (data is Map && data['message'] is String) return data['message'] as String;
    return 'Code sent';
  }

  Future<AuthResult> verifyOtp({required String phone, required String code}) async {
    final data = await _api.post('/auth/otp/verify', data: {'phone': phone, 'code': code});
    return AuthResult.fromJson((data as Map).cast<String, dynamic>());
  }

  /// Sends a fresh verification code to the signed-in user's own number. Signup already sends
  /// the first one. 400s if the number is already verified or missing.
  Future<String> requestPhoneVerification() async {
    final data = await _api.post('/users/me/phone/request-otp');
    if (data is Map && data['message'] is String) return data['message'] as String;
    return 'Code sent';
  }

  /// Returns the updated user, now with `phoneVerified: true`.
  Future<User> verifyPhone(String code) async {
    final data = await _api.post('/users/me/phone/verify-otp', data: {'code': code});
    return User.fromJson(((data as Map)['user'] as Map).cast<String, dynamic>());
  }

  /// Emails a 6-digit reset code. The reply is generic whether or not the
  /// address has an account.
  Future<void> forgotPassword(String email) async {
    await _api.post('/auth/forgot-password', data: {'email': email});
  }

  /// Redeems the emailed code (`POST /auth/reset-password`).
  Future<void> resetPassword({required String email, required String code, required String newPassword}) async {
    await _api.post('/auth/reset-password', data: {'email': email, 'code': code, 'newPassword': newPassword});
  }

  Future<User> getMe() async {
    final data = await _api.get('/users/me');
    return User.fromJson((data as Map).cast<String, dynamic>());
  }

  /// `PUT /users/me` returns the raw Mongoose document — it leaks
  /// `passwordHash` and drops the computed `role` field. We discard that body
  /// and re-read `GET /users/me` so callers always get a clean, fully-populated
  /// user.
  Future<User> updateMe(Map<String, dynamic> changes) async {
    await _api.put('/users/me', data: changes);
    return getMe();
  }

  Future<void> changePassword({required String userId, required String password}) async {
    await _api.put('/users/$userId/password', data: {'password': password});
  }

  /// Fire-and-forget: the local session is cleared regardless of the outcome,
  /// so a failure here must not block logout.
  Future<void> logout() async {
    try {
      await _api.post('/auth/logout');
    } catch (_) {
      // Intentionally ignored — clearing the local token is what matters.
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(apiClientProvider));
});
