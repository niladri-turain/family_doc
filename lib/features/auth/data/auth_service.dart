import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/cached_api.dart';
import '../../../core/storage/api_cache.dart';
import 'models/otp_request_response.dart';
import 'models/user_model.dart';
import 'models/verify_otp_response.dart';

/// Auth and current-user API calls.
class AuthService {
  AuthService(this._api, this._cache);

  final ApiClient _api;
  final ApiCache _cache;

  /// Body matches Postman: {"mobile": "+919876543210"}
  Future<OtpRequestResponse> requestOtp(String mobile) async {
    final data = await _api.post(
      ApiEndpoints.requestOtp,
      body: {'mobile': mobile},
      auth: false,
    );
    return OtpRequestResponse.fromJson(data as Map<String, dynamic>);
  }

  /// Body matches Postman: {"mobile": "7059238072", "otp": "504709"}
  Future<VerifyOtpResponse> verifyOtp(String mobile, String otp) async {
    final data = await _api.post(
      ApiEndpoints.verifyOtp,
      body: {'mobile': mobile, 'otp': otp},
      auth: false,
    );
    return VerifyOtpResponse.fromJson(data as Map<String, dynamic>);
  }

  /// GET /api/v1/users/me → {"user": {"id", "mobile", "createdAt"}}
  /// (the saved one when offline).
  Future<UserModel> getMe() async {
    final data = await getWithCache(_api, _cache, 'me', ApiEndpoints.me);
    return UserModel.fromJson(
      (data as Map<String, dynamic>)['user'] as Map<String, dynamic>,
    );
  }

  /// DELETE /api/v1/users/me with body {"mobile": "the account's own number"}
  /// → {"message": "Account Successfully Deleted"}. Permanent on the server.
  Future<String> deleteAccount(String mobile) async {
    final data = await _api.delete(ApiEndpoints.me, body: {'mobile': mobile});
    final message = data is Map<String, dynamic> ? data['message'] : null;
    return message is String && message.isNotEmpty
        ? message
        : 'Account deleted';
  }

  /// POST /api/v1/auth/logout {"refreshToken": "..."} → 204
  Future<void> logout(String refreshToken) =>
      _api.post(ApiEndpoints.logout, body: {'refreshToken': refreshToken});
}
