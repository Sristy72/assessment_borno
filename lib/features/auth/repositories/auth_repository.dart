import '../../../core/network/network_result.dart';
import '../models/auth_models.dart';
import '../models/request/login_request_model.dart';
import '../models/request/register_request_model.dart';

abstract class AuthRepository {
  NetworkResult<AuthResultModel> login(LoginRequestModel request);
  NetworkResult<AuthResultModel> register(RegisterRequestModel request);
  NetworkResult<TokenPairModel> refreshToken(String refreshToken);
  NetworkResult<void> logout();
  NetworkResult<void> logoutAll();
  NetworkResult<List<SessionModel>> getSessions();
  NetworkResult<void> revokeSession(String sessionId);
  NetworkResult<void> forgotPassword(String email);
  NetworkResult<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  });
  NetworkResult<UserModel> getProfile();
  NetworkResult<UserModel> updateProfile({required String name});
  NetworkResult<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });
}
