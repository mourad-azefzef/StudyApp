
import 'package:signalr_netcore/signalr_client.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api_service.dart';

class StudyRoomHubService {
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
      '$apiBase/hubs/studyrooms',
      options: HttpConnectionOptions(
        accessTokenFactory: () async => token,
      ),
    )
        .withAutomaticReconnect()
        .build();

    await _connection!.start();
  }

  void onMessage(MethodInvocationFunc handler) {
    _connection?.on('ReceiveMessage', handler);
  }

  void onMemberConnected(MethodInvocationFunc handler) {
    _connection?.on('MemberConnected', handler);
  }

  void onMemberStatusChanged(MethodInvocationFunc handler) {
    _connection?.on('MemberStatusChanged', handler);
  }

  Future<void> joinRoom(String roomId) async {
    await _connection?.invoke(
      'JoinRoom',
      args: [roomId],
    );
  }

  Future<void> updateStatus(String roomId, int status) async {
    await _connection?.invoke(
      'UpdateStatus',
      args: [roomId, status],
    );
  }

  Future<void> sendMessage(
      String roomId,
      String content,
      ) async {
    await _connection?.invoke(
      'SendMessage',
      args: [roomId, content],
    );
  }

  Future<void> leaveRoom(String roomId) async {
    await _connection?.invoke(
      'LeaveRoom',
      args: [roomId],
    );
  }

  Future<void> disconnect() async {
    await _connection?.stop();
    _connection = null;
  }
}
