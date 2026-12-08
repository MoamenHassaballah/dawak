import 'package:dawak/network/api_endpoints.dart';
import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

class SocketService {
  static final SocketService instance = SocketService._internal();

  SocketService._internal();

  IO.Socket? _socket;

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

      // Avoid creating another socket if one is already connecting.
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
      debugPrint('Socket connected: ${_socket!.id}');
    });

    _socket!.onDisconnect((_) {
      debugPrint('Socket disconnected');
    });

    _socket!.onConnectError((error) {
      debugPrint('Socket connection error: $error');
    });

    _socket!.on('new_request', (data) {
      debugPrint('New medicine request: $data');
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

  void listenForNewResponse(void Function(Map<String, dynamic>) onRequest) {
    socket.off('new_response');

    socket.on('new_response', (data) {
      if (data is Map) {
        onRequest(Map<String, dynamic>.from(data));
      }
    });
  }

  void stopListeningForNewRequests() {
    _socket?.off('new_request');
  }

  void stopListeningForNewResponse() {
    _socket?.off('new_response');
  }

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }
}
