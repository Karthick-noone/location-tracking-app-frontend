import 'package:dio/dio.dart';
import '../models/models.dart';
import 'storage.dart';

class ApiClient {
  ApiClient._() {
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (o, h) {
        final hasAuthorization =
            o.headers.keys.any((key) => key.toLowerCase() == 'authorization');
        if (_token != null && !hasAuthorization) {
          o.headers['Authorization'] = 'Bearer $_token';
        }
        h.next(o);
      },
      onError: (e, h) {
        if (e.response?.statusCode == 401 &&
            _token != null &&
            e.requestOptions.extra['skipUnauthorized'] != true) {
          onUnauthorized?.call();
        }
        h.next(e);
      },
    ));
  }
  static final ApiClient I = ApiClient._();

  final Dio dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 12),
    receiveTimeout: const Duration(seconds: 20),
    sendTimeout: const Duration(seconds: 20),
    headers: {'Content-Type': 'application/json'},
  ));

  String? _token;
  void Function()? onUnauthorized;

  void setToken(String? t) => _token = t;

  Future<void> loadBaseUrl() async {
    dio.options.baseUrl = await Storage.apiUrl;
  }

  static String errorMessage(Object e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map && data['error'] is String)
        return data['error'] as String;
      if (e.response?.statusCode == 409) {
        return 'This user is already logged in on another device.';
      }
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.sendTimeout:
          return 'Server is taking too long. Check your connection.';
        case DioExceptionType.connectionError:
          return 'Unable to connect right now. Please check your internet connection and try again.';
        default:
          return 'Request failed (${e.response?.statusCode ?? 'no response'})';
      }
    }
    return 'Something went wrong';
  }

  // ---- auth
  Future<({String token, AppUser user})> login(String u, String p) async {
    final r =
        await dio.post('/auth/login', data: {'username': u, 'password': p});
    return (
      token: r.data['token'] as String,
      user: AppUser.fromJson(r.data['user'] as Map<String, dynamic>),
    );
  }

  Future<({String token, AppUser user})> activateStaffLogin(
      String pendingToken) async {
    final r = await dio.post(
      '/auth/activate',
      options: Options(headers: {'Authorization': 'Bearer $pendingToken'}),
    );
    return (
      token: r.data['token'] as String,
      user: AppUser.fromJson(r.data['user'] as Map<String, dynamic>),
    );
  }

  Future<void> logoutSession(String token) async {
    await dio.post(
      '/auth/logout',
      options: Options(
        headers: {'Authorization': 'Bearer $token'},
        extra: {'skipUnauthorized': true},
      ),
    );
  }

  // ---- admin
  Future<List<StaffInfo>> liveStaff() async {
    final r = await dio.get('/admin/live');
    return (r.data as List)
        .map((e) => StaffInfo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> addStaff(String name, String username, String password) =>
      dio.post('/admin/staff',
          data: {'name': name, 'username': username, 'password': password});

  Future<void> setActive(int id, bool active) =>
      dio.patch('/admin/staff/$id', data: {'is_active': active});

  Future<void> resetPassword(int id, String password) =>
      dio.patch('/admin/staff/$id', data: {'password': password});

  Future<void> changeOwnPassword(String currentPassword, String newPassword) =>
      dio.patch(
        '/admin/me/password',
        data: {
          'current_password': currentPassword,
          'new_password': newPassword
        },
      );

  Future<void> deleteStaff(int id) => dio.delete('/admin/staff/$id');

  Future<
      ({
        StaffInfo? staff,
        List<TrackPoint> points,
        String? place,
        String? address
      })> latest(int id, {DateTime? since}) async {
    final r = await dio.get('/admin/staff/$id/latest',
        queryParameters:
            since == null ? null : {'since': since.toUtc().toIso8601String()});
    final staff = r.data['staff'] == null
        ? null
        : StaffInfo.fromJson(r.data['staff'] as Map<String, dynamic>);
    final pts = (r.data['points'] as List)
        .map((e) => TrackPoint.fromJson(e as Map<String, dynamic>))
        .toList();
    return (
      staff: staff,
      points: pts,
      place: r.data['place'] as String?,
      address: r.data['address'] as String?,
    );
  }

  /// Place name for coordinates (server caches results).
  Future<({String? place, String? address})> geocode(
      double lat, double lng) async {
    final r = await dio
        .get('/admin/geocode', queryParameters: {'lat': lat, 'lng': lng});
    return (
      place: r.data['place'] as String?,
      address: r.data['address'] as String?
    );
  }

  Future<List<WorkSession>> sessions(int id) async {
    final r = await dio.get('/admin/staff/$id/sessions');
    return (r.data as List)
        .map((e) => WorkSession.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<TrackPoint>> route(int id, int sessionId) async {
    final r = await dio.get('/admin/staff/$id/route',
        queryParameters: {'session_id': sessionId});
    return (r.data as List)
        .map((e) => TrackPoint.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // ---- staff
  Future<({int id, DateTime clockInAt})> clockIn() async {
    final r = await dio.post('/attendance/clock-in');
    return (
      id: (r.data['session_id'] as num).toInt(),
      clockInAt: DateTime.parse(r.data['clock_in_at'].toString()).toUtc(),
    );
  }

  Future<void> clockOut() => dio.post('/attendance/clock-out');

  Future<({int id, DateTime clockInAt})?> currentSession() async {
    final r = await dio.get('/attendance/current');
    if (r.data['session_id'] == null) return null;
    return (
      id: (r.data['session_id'] as num).toInt(),
      clockInAt: DateTime.parse(r.data['clock_in_at'].toString()).toUtc(),
    );
  }
}
