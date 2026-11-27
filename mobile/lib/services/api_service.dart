import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// 10.0.2.2 = ton PC vu depuis l'émulateur Android
const String apiBase = 'http://10.0.2.2:5114';

class ApiService {
  static final ApiService instance = ApiService._();
  ApiService._();

  final _storage = const FlutterSecureStorage();
  final Dio _dio = Dio(BaseOptions(
    baseUrl: apiBase,
    connectTimeout: const Duration(seconds: 8),
    receiveTimeout: const Duration(seconds: 8),
  ));

  Future<void> _auth() async {
    final token = await _storage.read(key: 'token');
    _dio.options.headers['Authorization'] = token == null ? null : 'Bearer $token';
  }

  Future<bool> hasToken() async => (await _storage.read(key: 'token')) != null;
  Future<void> logout() => _storage.delete(key: 'token');

  // Message d'erreur lisible pour l'interface
  String errMsg(Object e, [String fallback = 'Action impossible.']) {
    if (e is DioException) {
      final d = e.response?.data;
      if (d is Map && d['message'] != null) return d['message'].toString();
      if (e.response?.statusCode == 400) return 'Vérifie les champs saisis.';
    }
    return fallback;
  }

  Future<dynamic> _get(String path, {Map<String, dynamic>? q}) async {
    await _auth();
    return (await _dio.get(path, queryParameters: q)).data;
  }

  Future<dynamic> _send(String path, [Object? data]) async {
    await _auth();
    return (await _dio.post(path, data: data)).data;
  }

  Future<Map<String, dynamic>> _postMap(String path, [Object? data]) async =>
      Map<String, dynamic>.from(await _send(path, data));

  Future<String?> login(String email, String password) async {
    try {
      final r = await _dio.post('/api/auth/login', data: {'email': email, 'password': password});
      await _storage.write(key: 'token', value: r.data['token']);
      return null;
    } catch (e) {
      return errMsg(e, 'Connexion impossible au serveur.');
    }
  }

  Future<String?> register(Map<String, dynamic> body) async {
    try {
      final r = await _dio.post('/api/auth/register', data: body);
      await _storage.write(key: 'token', value: r.data['token']);
      return null;
    } catch (e) {
      return errMsg(e, 'Inscription impossible.');
    }
  }

  Future<Map<String, dynamic>> profile() async =>
      Map<String, dynamic>.from(await _get('/api/users/profile'));

  Future<Map<String, dynamic>?> activeSession() async {
    try {
      return Map<String, dynamic>.from(await _get('/api/sessions/active'));
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> start(int mode, {String? subjectId, int? targetSeconds, String? taskId}) =>
      _postMap('/api/sessions/start',
          {'mode': mode, 'subjectId': subjectId, 'targetSeconds': targetSeconds, 'taskId': taskId});
  Future<Map<String, dynamic>> pause() => _postMap('/api/sessions/pause');
  Future<Map<String, dynamic>> resume() => _postMap('/api/sessions/resume');
  Future<Map<String, dynamic>> stop() => _postMap('/api/sessions/stop');

  Future<List<dynamic>> history() async =>
      List<dynamic>.from(await _get('/api/sessions/history', q: {'take': 100}));

  Future<Map<String, dynamic>> dashboard() async =>
      Map<String, dynamic>.from(await _get('/api/statistics/dashboard'));

  Future<List<dynamic>> subjects() async => List<dynamic>.from(await _get('/api/subjects'));
  Future<Map<String, dynamic>> addSubject(String name) =>
      _postMap('/api/subjects', {'name': name});

  // ---- Phase 2 ----
  Future<List<dynamic>> challenges() async => List<dynamic>.from(await _get('/api/challenges'));
  Future<Map<String, dynamic>> createChallenge(Map<String, dynamic> body) =>
      _postMap('/api/challenges', body);
  Future<Map<String, dynamic>> joinChallenge(String id) => _postMap('/api/challenges/$id/join');
  Future<Map<String, dynamic>> joinByCode(String code) =>
      _postMap('/api/challenges/join-by-code', {'code': code});
  Future<Map<String, dynamic>> ranking(String id) async =>
      Map<String, dynamic>.from(await _get('/api/challenges/$id/ranking'));
  Future<List<dynamic>> weekly() async =>
      List<dynamic>.from(await _get('/api/leaderboard/weekly'));
  Future<Map<String, dynamic>> progress() async =>
      Map<String, dynamic>.from(await _get('/api/progress'));
  // ---- Planificateur ----
  Future<List<dynamic>> tasks() async => List<dynamic>.from(await _get('/api/tasks'));
  Future<Map<String, dynamic>> addTask(Map<String, dynamic> body) =>
      _postMap('/api/tasks', body);
  Future<Map<String, dynamic>> updateTask(String id, Map<String, dynamic> body) async {
    await _auth();
    return Map<String, dynamic>.from((await _dio.put('/api/tasks/$id', data: body)).data);
  }
  Future<Map<String, dynamic>> completeTask(String id) =>
      _postMap('/api/tasks/$id/complete');
  Future<void> deleteTask(String id) async {
    await _auth();
    await _dio.delete('/api/tasks/$id');
  }
}


