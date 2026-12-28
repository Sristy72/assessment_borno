import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutx_core/core/debug_print.dart';
import 'package:get/get.dart';

import 'api_client.dart';
import 'constants/api_constants.dart';
import 'services/auth_storage_service.dart';
import 'services/connectivity_service.dart';

enum WsConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
}

class LmsWebSocketClient extends GetxService {
  static LmsWebSocketClient get instance => Get.find<LmsWebSocketClient>();

  final AuthStorageService _authStorage;
  final ApiClient _apiClient;
  final ConnectivityService _connectivity;

  LmsWebSocketClient({
    AuthStorageService? authStorage,
    ApiClient? apiClient,
    ConnectivityService? connectivity,
  })  : _authStorage = authStorage ?? AuthStorageService(),
        _apiClient = apiClient ?? ApiClient(),
        _connectivity = connectivity ?? ConnectivityService.instance;

  final Rx<WsConnectionState> connectionState =
      WsConnectionState.disconnected.obs;

  final StreamController<Map<String, dynamic>> _eventController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get events => _eventController.stream;

  WebSocket? _socket;
  StreamSubscription? _socketSub;
  StreamSubscription<bool>? _connSub;
  Timer? _pingTimer;
  Timer? _reconnectTimer;

  bool _manualDisconnect = false;
  bool _isConnecting = false;
  int _reconnectAttempt = 0;
  final Set<String> _subscribedCourseIds = <String>{};

  Future<void> Function()? onSessionRevoked;

  @override
  void onInit() {
    super.onInit();
    _connSub = _connectivity.connectivityStream.listen((connected) {
      if (connected && !_manualDisconnect && !isConnected) {
        _reconnectAttempt = 0;
        connect();
      } else if (!connected) {
        connectionState.value = WsConnectionState.disconnected;
      }
    });
  }

  bool get isConnected =>
      _socket != null &&
      _socket!.readyState == WebSocket.open &&
      connectionState.value == WsConnectionState.connected;

  Future<void> connect() async {
    if (_isConnecting || isConnected) return;
    if (!_connectivity.isConnected) {
      connectionState.value = WsConnectionState.disconnected;
      return;
    }

    final token = await _authStorage.getAccessToken();
    if (token == null || token.isEmpty) return;

    _manualDisconnect = false;
    _isConnecting = true;
    connectionState.value = _reconnectAttempt > 0
        ? WsConnectionState.reconnecting
        : WsConnectionState.connecting;

    try {
      // Proactively refresh if token is expiring soon before opening WS.
      var activeToken = token;
      if (await _authStorage.isAccessTokenExpiringSoon()) {
        final refreshed = await _apiClient.refreshSessionTokens();
        if (refreshed) {
          activeToken = (await _authStorage.getAccessToken()) ?? token;
        }
      }

      final ws = await WebSocket.connect(
        ApiConstants.webSocketUrl,
        headers: {'Authorization': 'Bearer $activeToken'},
      ).timeout(const Duration(seconds: 10));

      _socket = ws;
      _isConnecting = false;
      _reconnectAttempt = 0;

      // Also send explicit auth frame per Swagger contract.
      _sendRaw({
        'type': 'auth',
        'data': {'token': activeToken},
      });

      _socketSub = ws.listen(
        _onMessage,
        onError: (err) {
          DPrint.error('WebSocket error: $err');
          _handleDisconnect(ws.closeCode);
        },
        onDone: () {
          final code = ws.closeCode;
          DPrint.warn('WebSocket closed (code=$code, reason=${ws.closeReason})');
          _handleDisconnect(code);
        },
        cancelOnError: false,
      );

      _startPingTimer();
    } catch (e) {
      _isConnecting = false;
      DPrint.error('WebSocket connect failed: $e');
      _scheduleReconnect();
    }
  }

  void _onMessage(dynamic raw) {
    try {
      final decoded = jsonDecode(raw.toString());
      if (decoded is! Map<String, dynamic>) return;
      final type = decoded['type']?.toString() ?? '';

      if (kDebugMode && type != 'pong') {
        DPrint.log('WS <- $type: ${decoded['data']}');
      }

      if (type == 'auth.ok') {
        connectionState.value = WsConnectionState.connected;
        // Re-subscribe any active course rooms after (re)connecting.
        for (final courseId in _subscribedCourseIds) {
          _sendRaw({
            'type': 'course.subscribe',
            'data': {'courseId': courseId},
          });
        }
      }

      _eventController.add(decoded);
    } catch (e) {
      DPrint.error('Failed parsing WS frame: $e');
    }
  }

  Future<void> _handleDisconnect(int? closeCode) async {
    _stopPingTimer();
    await _socketSub?.cancel();
    _socketSub = null;
    _socket = null;
    _isConnecting = false;

    if (_manualDisconnect) {
      connectionState.value = WsConnectionState.disconnected;
      return;
    }

    if (closeCode == 4403) {
      connectionState.value = WsConnectionState.disconnected;
      await onSessionRevoked?.call();
      return;
    }

    if (closeCode == 4401) {
      connectionState.value = WsConnectionState.reconnecting;
      final refreshed = await _apiClient.refreshSessionTokens();
      if (refreshed) {
        _reconnectAttempt = 0;
        await connect();
      } else {
        await onSessionRevoked?.call();
      }
      return;
    }

    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_manualDisconnect || !_connectivity.isConnected) {
      connectionState.value = WsConnectionState.disconnected;
      return;
    }

    _reconnectAttempt++;
    final seconds = (2 * (1 << (_reconnectAttempt - 1).clamp(0, 4))).clamp(2, 30);
    connectionState.value = WsConnectionState.reconnecting;

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: seconds), () {
      if (!_manualDisconnect) {
        connect();
      }
    });
  }

  void _startPingTimer() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (isConnected) {
        _sendRaw({'type': 'ping', 'data': {}});
      }
    });
  }

  void _stopPingTimer() {
    _pingTimer?.cancel();
    _pingTimer = null;
  }

  void _sendRaw(Map<String, dynamic> frame) {
    final socket = _socket;
    if (socket == null || socket.readyState != WebSocket.open) return;
    try {
      socket.add(jsonEncode(frame));
    } catch (e) {
      DPrint.error('WS send error: $e');
    }
  }

  void subscribeCourse(String courseId) {
    _subscribedCourseIds.add(courseId);
    if (isConnected) {
      _sendRaw({
        'type': 'course.subscribe',
        'data': {'courseId': courseId},
      });
    }
  }

  void unsubscribeCourse(String courseId) {
    _subscribedCourseIds.remove(courseId);
    if (isConnected) {
      _sendRaw({
        'type': 'course.unsubscribe',
        'data': {'courseId': courseId},
      });
    }
  }

  bool sendMessage({
    required String courseId,
    required String body,
    required String clientId,
    String? requestId,
  }) {
    if (!isConnected) return false;
    _sendRaw({
      'type': 'message.send',
      'data': {
        'courseId': courseId,
        'body': body,
        'clientId': clientId,
      },
      if (requestId != null) 'requestId': requestId,
    });
    return true;
  }

  void sendTyping(String courseId) {
    if (!isConnected) return;
    _sendRaw({
      'type': 'typing',
      'data': {'courseId': courseId},
    });
  }

  Future<void> disconnect({bool clearSubscriptions = true}) async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _stopPingTimer();
    if (clearSubscriptions) {
      _subscribedCourseIds.clear();
    }
    await _socketSub?.cancel();
    _socketSub = null;
    try {
      await _socket?.close();
    } catch (_) {}
    _socket = null;
    _isConnecting = false;
    connectionState.value = WsConnectionState.disconnected;
  }

  @override
  void onClose() {
    _connSub?.cancel();
    disconnect();
    _eventController.close();
    super.onClose();
  }
}
