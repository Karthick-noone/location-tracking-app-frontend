import 'dart:async';
import 'dart:ui';

import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:uuid/uuid.dart';

import '../core/storage.dart';
import 'local_queue.dart';

/// UI-side controls for the background tracking service.
class TrackingService {
  static Future<void> initialize() async {
    await FlutterBackgroundService().configure(
      androidConfiguration: AndroidConfiguration(
        onStart: trackingOnStart,
        autoStart: false,
        isForegroundMode: true,
        initialNotificationTitle: '',
        initialNotificationContent: '',
        foregroundServiceNotificationId: 8841,
        foregroundServiceTypes: [AndroidForegroundType.location],
      ),
      iosConfiguration: IosConfiguration(autoStart: false),
    );
  }

  static Future<bool> isRunning() => FlutterBackgroundService().isRunning();

  static Future<void> start() async {
    final s = FlutterBackgroundService();
    if (await s.isRunning()) {
      s.invoke('stop');
      await Future.delayed(const Duration(seconds: 2));
    }
    await s.startService();
  }

  /// Asks the service to upload what is queued, then stop.
  static Future<void> stopAndFlush() async {
    final s = FlutterBackgroundService();
    if (!await s.isRunning()) return;
    final done = Completer<void>();
    final sub = s.on('stopped').listen((_) {
      if (!done.isCompleted) done.complete();
    });
    s.invoke('stop');
    await done.future.timeout(const Duration(seconds: 12), onTimeout: () {});
    await sub.cancel();
  }
}

/// Entry point of the background isolate.
@pragma('vm:entry-point')
Future<void> trackingOnStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();
  final runner = _TrackerRunner(service);
  await runner.start();
}

class _TrackerRunner {
  _TrackerRunner(this.service);
  final ServiceInstance service;

  static const _uuid = Uuid();
  StreamSubscription<Position>? _pos;
  StreamSubscription? _conn;
  Timer? _heartbeatTimer;
  Timer? _retryTimer;
  late Dio _dio;
  int _sessionId = 0;
  int _intervalSeconds = 10;
  bool _stopping = false;

  Future<void> start() async {
    final token = await Storage.token;
    final sid = await Storage.sessionId;
    if (token == null || sid == null) {
      service.stopSelf();
      return;
    }
    _sessionId = sid;
    _dio = Dio(BaseOptions(
      baseUrl: await Storage.apiUrl,
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
    ));

    if (service is AndroidServiceInstance) {
      final a = service as AndroidServiceInstance;
      await a.setAsForegroundService();
      await a.setForegroundNotificationInfo(
        title: '',
        content: '',
      );
    }

    service.on('stop').listen((_) => _stop());

    _listen();
    _heartbeat();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 20), (_) => _heartbeat());
    _retryTimer = Timer.periodic(const Duration(seconds: 30), (_) => flushQueue(_dio));
    _conn = Connectivity().onConnectivityChanged.listen((r) {
      if (!r.contains(ConnectivityResult.none)) flushQueue(_dio);
    });
    flushQueue(_dio); // anything left over from earlier
  }

  void _listen() {
    _pos?.cancel();
    final fast = _intervalSeconds <= 5;
    final settings = AndroidSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: fast ? 10 : 20,
      intervalDuration: Duration(seconds: _intervalSeconds),
    );
    _pos = Geolocator.getPositionStream(locationSettings: settings).listen(
      _onPosition,
      onError: (_) {}, // e.g. location switched off; heartbeat reports it
    );
  }

  Future<void> _onPosition(Position p) async {
    if (_stopping) return;
    await LocalQueue.insert({
      'id': _uuid.v4(),
      'session_id': _sessionId,
      'lat': p.latitude,
      'lng': p.longitude,
      'accuracy': p.accuracy,
      'speed': p.speed,
      'heading': p.heading,
      'is_mocked': p.isMocked ? 1 : 0,
      'recorded_at': p.timestamp.toUtc().toIso8601String(),
    });
    flushQueue(_dio);
  }

  Future<void> _heartbeat() async {
    if (_stopping) return;
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      int? battery;
      try {
        battery = await Battery().batteryLevel;
      } catch (_) {}
      final r = await _dio.post('/device/heartbeat',
          data: {'location_enabled': enabled, 'battery': battery});
      final iv = (r.data['interval_seconds'] as num?)?.toInt();
      if (iv != null && iv != _intervalSeconds) {
        _intervalSeconds = iv;
        _listen(); // speed up while the admin is watching, slow down otherwise
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) _stop();
    } catch (_) {}
  }

  Future<void> _stop() async {
    if (_stopping) return;
    _stopping = true;
    await _pos?.cancel();
    _heartbeatTimer?.cancel();
    _retryTimer?.cancel();
    await _conn?.cancel();
    for (var i = 0; i < 3; i++) {
      if (await flushQueue(_dio)) break;
      await Future.delayed(const Duration(seconds: 1));
    }
    service.invoke('stopped');
    service.stopSelf();
  }
}
