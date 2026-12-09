import 'dart:async';

import 'package:dawak/network/api_endpoints.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

class SocketService {
  static final SocketService instance = SocketService._internal();

  SocketService._internal();

  IO.Socket? _socket;
  final ValueNotifier<bool> _connectionStatus = ValueNotifier(false);
  final StreamController<Map<String, dynamic>> _newResponses =
      StreamController<Map<String, dynamic>>.broadcast();

  ValueListenable<bool> get connectionStatus => _connectionStatus;
  Stream<Map<String, dynamic>> get newResponses => _newResponses.stream;

  IO.Socket get socket {
    if (_socket == null) {
      throw Exception('Socket has not been initialized. Call connect() first.');
    }

    return _socket!;
  }

  bool get isConnected => _socket?.connected ?? false;

  Future<void> connect(String accessToken) async {
    if (_socket != null) {
      if (_socket!.connected) return;

      _socket!.connect();
      return;
    }
    _socket = IO.io(
      ApiEndpoints.baseUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': accessToken})
          .enableAutoConnect()
          .build(),
    );

    _socket!.onConnect((_) {
      _connectionStatus.value = true;
      debugPrint('Socket connected: ${_socket!.id}');
    });

    _socket!.onDisconnect((_) {
      _connectionStatus.value = false;
      debugPrint('Socket disconnected');
    });

    _socket!.onConnectError((error) {
      _connectionStatus.value = false;
      debugPrint('Socket connection error: $error');
    });

    _socket!.on('new_request', (data) {
      debugPrint('New medicine request: $data');
    });

    _socket!.on('new_response', (data) {
      if (data is Map) {
        _newResponses.add(Map<String, dynamic>.from(data));
      }
    });
  }

  void listenForNewRequests(void Function(Map<String, dynamic>) onRequest) {
    socket.off('new_request');

    socket.on('new_request', (data) {
      if (data is Map) {
        onRequest(Map<String, dynamic>.from(data));
      }
    });
  }

  void stopListeningForNewRequests() {
    _socket?.off('new_request');
  }

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _connectionStatus.value = false;
  }
}
