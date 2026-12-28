import '../../../core/network/api_client.dart';
import '../../../core/network/constants/api_constants.dart';
import '../../../core/network/network_result.dart';
import '../models/auth_models.dart';
import '../models/request/login_request_model.dart';
import '../models/request/register_request_model.dart';
import 'auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  final ApiClient _apiClient;

  AuthRepositoryImpl({required ApiClient apiClient}) : _apiClient = apiClient;

  @override
  NetworkResult<AuthResultModel> login(LoginRequestModel request) {
    return _apiClient.post<AuthResultModel>(
      endpoint: ApiConstants.auth.login,
      data: request.toJson(),
      requiresAuth: false,
      fromJsonT: (json) => AuthResultModel.fromJson(json as Map<String, dynamic>),
    );
  }

  @override
  NetworkResult<AuthResultModel> register(RegisterRequestModel request) {
    return _apiClient.post<AuthResultModel>(
      endpoint: ApiConstants.auth.register,
      data: request.toJson(),
      requiresAuth: false,
      fromJsonT: (json) => AuthResultModel.fromJson(json as Map<String, dynamic>),
    );
  }

  @override
  NetworkResult<TokenPairModel> refreshToken(String refreshToken) {
    return _apiClient.post<TokenPairModel>(
      endpoint: ApiConstants.auth.refresh,
      data: {'refreshToken': refreshToken},
      requiresAuth: false,
      fromJsonT: (json) => TokenPairModel.fromJson(json as Map<String, dynamic>),
    );
  }

  @override
  NetworkResult<void> logout() {
    return _apiClient.post<void>(
      endpoint: ApiConstants.auth.logout,
      fromJsonT: (_) {},
    );
  }

  @override
  NetworkResult<void> logoutAll() {
    return _apiClient.post<void>(
      endpoint: ApiConstants.auth.logoutAll,
      fromJsonT: (_) {},
    );
  }

  @override
  NetworkResult<List<SessionModel>> getSessions() {
    return _apiClient.get<List<SessionModel>>(
      endpoint: ApiConstants.auth.sessions,
      fromJsonT: (json) {
        final list = (json as List<dynamic>? ?? []);
        return list
            .whereType<Map<String, dynamic>>()
            .map(SessionModel.fromJson)
            .toList();
      },
    );
  }

  @override
  NetworkResult<void> revokeSession(String sessionId) {
    return _apiClient.delete<void>(
      endpoint: ApiConstants.auth.sessionById(sessionId),
      fromJsonT: (_) {},
    );
  }

  @override
  NetworkResult<void> forgotPassword(String email) {
    return _apiClient.post<void>(
      endpoint: ApiConstants.auth.forgotPassword,
      data: {'email': email},
      requiresAuth: false,
      fromJsonT: (_) {},
    );
  }

  @override
  NetworkResult<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) {
    return _apiClient.post<void>(
      endpoint: ApiConstants.auth.resetPassword,
      data: {
        'email': email,
        'code': code,
        'newPassword': newPassword,
      },
      requiresAuth: false,
      fromJsonT: (_) {},
    );
  }

  @override
  NetworkResult<UserModel> getProfile() {
    return _apiClient.get<UserModel>(
      endpoint: ApiConstants.profile.me,
      fromJsonT: (json) => UserModel.fromJson(json as Map<String, dynamic>),
    );
  }

  @override
  NetworkResult<UserModel> updateProfile({required String name}) {
    return _apiClient.patch<UserModel>(
      endpoint: ApiConstants.profile.me,
      data: {'name': name},
      fromJsonT: (json) => UserModel.fromJson(json as Map<String, dynamic>),
    );
  }

  @override
  NetworkResult<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _apiClient.post<void>(
      endpoint: ApiConstants.profile.password,
      data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
      fromJsonT: (_) {},
    );
  }
}
