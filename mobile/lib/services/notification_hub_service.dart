
import 'package:signalr_netcore/signalr_client.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api_service.dart';

class NotificationHubService {
  final FlutterSecureStorage _storage =
  const FlutterSecureStorage();

  HubConnection? _connection;

  bool get isConnected =>
      _connection?.state == HubConnectionState.Connected;

  Future<void> connect() async {
    if (isConnected) return;

    final token = await _storage.read(key: 'token');

    if (token == null || token.isEmpty) {
      throw Exception('Utilisateur non authentifié.');
    }

    _connection = HubConnectionBuilder()
        .withUrl(
      '$apiBase/hubs/notifications',
      options: HttpConnectionOptions(
        accessTokenFactory: () async => token,
      ),
    )
        .withAutomaticReconnect()
        .build();

    await _connection!.start();
  }

  void onNotification(MethodInvocationFunc handler) {
    _connection?.on('ReceiveNotification', handler);
  }

  Future<void> disconnect() async {
    await _connection?.stop();
    _connection = null;
  }
}
