import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/base/base_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/lms_websocket_client.dart';
import '../../../core/network/services/auth_storage_service.dart';
import '../../../core/network/services/connectivity_service.dart';
import '../../../core/storage/local_database.dart';
import '../../../core/sync/sync_engine.dart';
import '../models/auth_models.dart';
import '../models/request/login_request_model.dart';
import '../models/request/register_request_model.dart';
import '../repositories/auth_repository.dart';
import '../screens/login_screen.dart';

class AuthController extends BaseController {
  final AuthRepository _authRepo;
  final AuthStorageService _authStorage;
  final LocalDatabase _db;
  final ApiClient _apiClient;

  AuthController({
    AuthRepository? authRepo,
    AuthStorageService? authStorage,
    LocalDatabase? db,
    ApiClient? apiClient,
  })  : _authRepo = authRepo ?? Get.find<AuthRepository>(),
        _authStorage = authStorage ?? AuthStorageService(),
        _db = db ?? LocalDatabase.instance,
        _apiClient = apiClient ?? ApiClient();

  final Rx<UserModel?> currentUser = Rx<UserModel?>(null);
  final RxBool isAuthenticated = false.obs;
  final RxList<SessionModel> sessions = <SessionModel>[].obs;
  final RxBool isSessionsLoading = false.obs;

  String get _deviceName {
    if (Platform.isAndroid) return 'Android Student App';
    if (Platform.isIOS) return 'iOS Student App';
    return 'Flutter Student App';
  }

  @override
  void onInit() {
    super.onInit();
    _apiClient.onSessionInvalidated = _handleForcedLogout;
    if (Get.isRegistered<LmsWebSocketClient>()) {
      LmsWebSocketClient.instance.onSessionRevoked = _handleForcedLogout;
    }
  }

  /// Offline-first session restore:
  /// If tokens & cached user exist, let the student straight into their
  /// cached workspace even with zero internet, then sync in background.
  Future<bool> restoreSession() async {
    final hasTokens = await _authStorage.isAuthenticated();
    if (!hasTokens) {
      isAuthenticated.value = false;
      currentUser.value = null;
      return false;
    }

    final cachedUserMap = _db.getUserProfile();
    if (cachedUserMap != null) {
      currentUser.value = UserModel.fromJson(cachedUserMap);
      isAuthenticated.value = true;
    }

    if (ConnectivityService.instance.isConnected) {
      final profileResult = await _authRepo.getProfile();
      final valid = await profileResult.fold<Future<bool>>(
        (failure) async {
          if (failure.isSessionRevoked || failure.statusCode == 401) {
            await _clearLocalSession();
            return false;
          }
          // Network/server transient issue: keep cached offline session if available
          return currentUser.value != null;
        },
        (success) async {
          currentUser.value = success.data;
          isAuthenticated.value = true;
          await _db.saveUserProfile(success.data.toJson());
          return true;
        },
      );

      if (valid) {
        _startAuthenticatedServices();
      }
      return valid;
    }

    // Offline path: stay logged in if we have a cached user profile.
    if (currentUser.value != null) {
      return true;
    }

    return false;
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    clearError();
    setLoading(true);
    try {
      final result = await _authRepo.login(
        LoginRequestModel(
          email: email.trim(),
          password: password,
          deviceName: _deviceName,
        ),
      );

      return await result.fold<Future<bool>>(
        (failure) async {
          setError(failure.message);
          return false;
        },
        (success) async {
          await _persistAuthResult(success.data);
          _startAuthenticatedServices();
          return true;
        },
      );
    } finally {
      setLoading(false);
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    clearError();
    setLoading(true);
    try {
      final result = await _authRepo.register(
        RegisterRequestModel(
          name: name.trim(),
          email: email.trim(),
          password: password,
          deviceName: _deviceName,
        ),
      );

      return await result.fold<Future<bool>>(
        (failure) async {
          setError(failure.message);
          return false;
        },
        (success) async {
          await _persistAuthResult(success.data);
          _startAuthenticatedServices();
          return true;
        },
      );
    } finally {
      setLoading(false);
    }
  }

  Future<bool> forgotPassword(String email) async {
    clearError();
    setLoading(true);
    try {
      final res = await _authRepo.forgotPassword(email.trim());
      return res.fold(
        (failure) {
          setError(failure.message);
          return false;
        },
        (_) => true,
      );
    } finally {
      setLoading(false);
    }
  }

  Future<bool> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    clearError();
    setLoading(true);
    try {
      final res = await _authRepo.resetPassword(
        email: email.trim(),
        code: code.trim(),
        newPassword: newPassword,
      );
      return res.fold(
        (failure) {
          setError(failure.message);
          return false;
        },
        (_) => true,
      );
    } finally {
      setLoading(false);
    }
  }

  Future<bool> updateProfile({required String name}) async {
    clearError();
    setLoading(true);
    try {
      final res = await _authRepo.updateProfile(name: name.trim());
      return await res.fold<Future<bool>>(
        (failure) async {
          setError(failure.message);
          return false;
        },
        (success) async {
          currentUser.value = success.data;
          await _db.saveUserProfile(success.data.toJson());
          return true;
        },
      );
    } finally {
      setLoading(false);
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    clearError();
    setLoading(true);
    try {
      final res = await _authRepo.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      return res.fold(
        (failure) {
          setError(failure.message);
          return false;
        },
        (_) => true,
      );
    } finally {
      setLoading(false);
    }
  }

  Future<void> fetchSessions() async {
    isSessionsLoading.value = true;
    try {
      final res = await _authRepo.getSessions();
      res.fold(
        (failure) => setError(failure.message),
        (success) => sessions.assignAll(success.data),
      );
    } finally {
      isSessionsLoading.value = false;
    }
  }

  Future<bool> revokeSession(String sessionId) async {
    final res = await _authRepo.revokeSession(sessionId);
    return res.fold(
      (failure) {
        setError(failure.message);
        return false;
      },
      (_) {
        sessions.removeWhere((s) => s.id == sessionId);
        return true;
      },
    );
  }

  Future<void> logout({bool allDevices = false}) async {
    setLoading(true);
    try {
      if (ConnectivityService.instance.isConnected) {
        if (allDevices) {
          await _authRepo.logoutAll();
        } else {
          await _authRepo.logout();
        }
      }
    } catch (_) {
      // Always clear local state even if server call fails offline.
    } finally {
      await _clearLocalSession();
      setLoading(false);
      Get.offAll(() => const LoginScreen());
    }
  }

  Future<void> _handleForcedLogout() async {
    if (!isAuthenticated.value) return;
    await _clearLocalSession();
    Get.offAll(() => const LoginScreen());
    Get.snackbar(
      'Session Ended',
      'Your session expired or was revoked. Please sign in again.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: Colors.red.shade700,
      colorText: Colors.white,
    );
  }

  Future<void> _persistAuthResult(AuthResultModel auth) async {
    // Only wipe local cache if a *different* user signs in.
    final prevUserId =
        await _authStorage.getUserId() ?? _db.getUserProfile()?['id']?.toString();
    if (prevUserId != null && prevUserId != auth.user.id) {
      await _db.clearAllUserData();
    }

    await _authStorage.storeAuthData(
      accessToken: auth.accessToken,
      refreshToken: auth.refreshToken,
      userId: auth.user.id,
      accessTokenExpiresAt: auth.accessTokenExpiresAt,
      sessionId: auth.sessionId,
    );
    await _db.saveUserProfile(auth.user.toJson());

    currentUser.value = auth.user;
    isAuthenticated.value = true;
  }

  Future<void> _clearLocalSession() async {
    if (Get.isRegistered<LmsWebSocketClient>()) {
      await LmsWebSocketClient.instance.disconnect();
    }
    // Keep local Hive cache on logout so cached courses, lessons, notes,
    // and offline progress remain available. Only clear auth credentials.
    await _authStorage.clearAuthData();
    if (Get.isRegistered<SyncEngine>()) {
      SyncEngine.instance.refreshStatsFromLocal();
    }
    sessions.clear();
    currentUser.value = null;
    isAuthenticated.value = false;
  }

  void _startAuthenticatedServices() {
    if (Get.isRegistered<SyncEngine>()) {
      SyncEngine.instance.syncNow();
    }
    if (Get.isRegistered<LmsWebSocketClient>()) {
      LmsWebSocketClient.instance.connect();
    }
  }
}
