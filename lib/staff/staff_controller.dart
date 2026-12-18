import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/api_client.dart';
import '../core/storage.dart';
import 'local_queue.dart';
import 'tracking_service.dart';

class StaffController extends ChangeNotifier {
  int? sessionId;
  DateTime? clockInAt;
  bool busy = false;
  bool restored = false;
  String? error;
  Timer? _tick;

  bool get clockedIn => sessionId != null;
  Duration get elapsed => clockInAt == null
      ? Duration.zero
      : DateTime.now().toUtc().difference(clockInAt!);

  void _startTick() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => notifyListeners());
  }

  void reset() {
    _tick?.cancel();
    sessionId = null;
    clockInAt = null;
    busy = false;
    restored = false;
    error = null;
    notifyListeners();
  }

  /// Called when the staff screen opens: syncs with the server and makes sure
  /// the tracking service matches the session state.
  Future<void> restore() async {
    try {
      final cur = await ApiClient.I.currentSession();
      if (cur != null) {
        sessionId = cur.id;
        clockInAt = cur.clockInAt;
        await Storage.setSession(cur.id, cur.clockInAt);
        if (!await TrackingService.isRunning()) await TrackingService.start();
        _startTick();
      } else {
        sessionId = null;
        clockInAt = null;
        await Storage.clearSession();
        await TrackingService.stopAndFlush();
      }
      await _flushLeftovers();
    } catch (_) {
      // Offline: trust what the phone remembers.
      final sid = await Storage.sessionId;
      final at = await Storage.clockInAt;
      if (sid != null && at != null) {
        sessionId = sid;
        clockInAt = at;
        if (!await TrackingService.isRunning()) await TrackingService.start();
        _startTick();
      }
    }
    restored = true;
    notifyListeners();
  }

  Future<bool> clockIn() async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      final r = await ApiClient.I.clockIn();
      sessionId = r.id;
      clockInAt = r.clockInAt;
      await Storage.setSession(r.id, r.clockInAt);
      await TrackingService.start();
      _startTick();
      return true;
    } catch (e) {
      error = ApiClient.errorMessage(e);
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> clockOut() async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await ApiClient.I.clockOut();
      await TrackingService.stopAndFlush();
      await _flushLeftovers();
      await Storage.clearSession();
      _tick?.cancel();
      sessionId = null;
      clockInAt = null;
      return true;
    } catch (e) {
      error = ApiClient.errorMessage(e);
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _flushLeftovers() async {
    try {
      await flushQueue(ApiClient.I.dio);
    } catch (_) {}
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}
