import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'auth_provider.dart';
import '../config/api_config.dart';
import '../utils/ui_helpers.dart';

typedef SocketCallback = void Function(dynamic data);

class SocketProvider extends ChangeNotifier {
  final AuthProvider authProvider;
  IO.Socket? _socket;

  final Map<String, List<SocketCallback>> _listeners = {};
  BuildContext? _context;

  SocketProvider({required this.authProvider});

  void setContext(BuildContext context) {
    _context = context;
  }

  Future<void> _initSocket() async {
    if (_socket != null) return;

    final token = authProvider.token;
    if (token == null) {
      debugPrint("DEBUG: SocketProvider: No auth token, cannot init socket");
      _showError("Not authenticated: cannot connect to socket.");
      return;
    }

    final orgId = authProvider.org?['id'];
    if (authProvider.isAdmin && orgId == null) {
      debugPrint(
        "DEBUG: SocketProvider: Admin missing org ID, cannot init socket",
      );
      _showError("No organization found for admin.");
      return;
    }

    final uri = ApiConfig.baseUrl;
    debugPrint("DEBUG: SocketProvider: Connecting to $uri");

    _socket = IO.io(
      uri,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .enableReconnection()
          .build(),
    );

    _socket!.onConnect((_) {
      debugPrint("DEBUG: SocketProvider: Connected to backend socket");

      if (orgId != null) {
        // The server only lets a logged-in user join their own org's room, so
        // send the current token (read fresh in case it was refreshed).
        _socket!.emit('join_org', {
          'org_id': orgId,
          'token': authProvider.token,
        });
      } else {
        _socket!.emit('join_user', {'user_id': authProvider.user?['id']});
      }
    });

    _socket!.onDisconnect(
      (_) => debugPrint("DEBUG: SocketProvider: Disconnected"),
    );
    _socket!.onConnectError((err) => _showError("Socket connect error: $err"));
    _socket!.onError((err) => _showError("Socket error: $err"));

    _socket!.onAny((event, data) {
      if (_listeners.containsKey(event)) {
        for (var callback in _listeners[event]!) {
          callback(data);
        }
      }
    });

    _socket!.connect();
  }

  void onEvent(String event, SocketCallback callback) {
    // Dispatch happens solely via the onAny handler reading _listeners —
    // registering directly on the socket as well would double-fire events
    // and leak callbacks that offEvent can't remove.
    _listeners.putIfAbsent(event, () => []);
    _listeners[event]!.add(callback);
  }

  void offEvent(String event, [SocketCallback? callback]) {
    if (!_listeners.containsKey(event)) return;
    if (callback != null) {
      _listeners[event]!.remove(callback);
    } else {
      _listeners[event] = [];
    }
  }

  Future<void> reconnectIfNeeded() async {
    if (_socket == null || !_socket!.connected) {
      disconnect();
      await _initSocket();
    }
  }

  void disconnect() {
    _socket?.disconnect();
    _socket = null;
    _listeners.clear();
  }

  void _showError(String message) {
    debugPrint("DEBUG: SocketProvider: $message");
    if (_context != null) {
      UIHelpers.showError(_context!, message);
    }
  }
}
