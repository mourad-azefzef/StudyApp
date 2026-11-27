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

  String _err(DioException e, String fallback) {
    final d = e.response?.data;
    if (d is Map && d['message'] != null) return d['message'].toString();
    if (e.response?.statusCode == 400) return 'Vérifie les champs (mot de passe : 8 caractères minimum).';
    return fallback;
  }

  Future<String?> login(String email, String password) async {
    try {
      final r = await _dio.post('/api/auth/login',
          data: {'email': email, 'password': password});
      await _storage.write(key: 'token', value: r.data['token']);
      return null;
    } on DioException catch (e) {
      return _err(e, 'Connexion impossible au serveur.');
    }
  }

  Future<String?> register(Map<String, dynamic> body) async {
    try {
      final r = await _dio.post('/api/auth/register', data: body);
      await _storage.write(key: 'token', value: r.data['token']);
      return null;
    } on DioException catch (e) {
      return _err(e, 'Inscription impossible.');
    }
  }

  Future<Map<String, dynamic>> profile() async {
    await _auth();
    final r = await _dio.get('/api/users/profile');
    return Map<String, dynamic>.from(r.data);
  }

  Future<Map<String, dynamic>?> activeSession() async {
    await _auth();
    try {
      final r = await _dio.get('/api/sessions/active');
      return Map<String, dynamic>.from(r.data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _post(String path, [Object? data]) async {
    await _auth();
    final r = await _dio.post(path, data: data);
    return Map<String, dynamic>.from(r.data);
  }

  Future<Map<String, dynamic>> start(int mode,
          {String? subjectId, int? targetSeconds}) =>
      _post('/api/sessions/start',
          {'mode': mode, 'subjectId': subjectId, 'targetSeconds': targetSeconds});
  Future<Map<String, dynamic>> pause() => _post('/api/sessions/pause');
  Future<Map<String, dynamic>> resume() => _post('/api/sessions/resume');
  Future<Map<String, dynamic>> stop() => _post('/api/sessions/stop');

  Future<List<dynamic>> history() async {
    await _auth();
    final r = await _dio.get('/api/sessions/history', queryParameters: {'take': 100});
    return List<dynamic>.from(r.data);
  }

  Future<Map<String, dynamic>> dashboard() async {
    await _auth();
    final r = await _dio.get('/api/statistics/dashboard');
    return Map<String, dynamic>.from(r.data);
  }

  Future<List<dynamic>> subjects() async {
    await _auth();
    final r = await _dio.get('/api/subjects');
    return List<dynamic>.from(r.data);
  }

  Future<Map<String, dynamic>> addSubject(String name) =>
      _post('/api/subjects', {'name': name});
}
