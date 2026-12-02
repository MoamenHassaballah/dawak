import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

class SocketService {
  static final SocketService instance = SocketService._internal();

  SocketService._internal();

  late IO.Socket socket;

  void connect() {
    socket = IO.io(
      'http://localhost:3001',
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .enableAutoConnect()
          .build(),
    );

    socket.onConnect((_) {
      debugPrint('Socket connected: ${socket.id}');
    });

    socket.onDisconnect((_) {
      debugPrint('Socket disconnected');
    });

    socket.onConnectError((error) {
      debugPrint('Socket connection error: $error');
    });
  }

  void disconnect() {
    socket.disconnect();
  }
}
