import 'package:latlong2/latlong.dart';

DateTime? _dt(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toUtc();
double? _d(dynamic v) => v == null ? null : (v as num).toDouble();

class AppUser {
  final int id;
  final String name;
  final String username;
  final String role;
  AppUser({required this.id, required this.name, required this.username, required this.role});

  bool get isAdmin => role == 'admin';

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as int,
        name: j['name'] as String,
        username: j['username'] as String,
        role: j['role'] as String,
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'username': username, 'role': role};
}

class StaffInfo {
  final int id;
  final String name;
  final String username;
  final bool isActive;
  final double? lat;
  final double? lng;
  final double? heading;
  final DateTime? recordedAt;
  final DateTime? lastSeenAt;
  final int? battery;
  final int? sessionId;
  final String status;

  StaffInfo({
    required this.id,
    required this.name,
    required this.username,
    required this.isActive,
    this.lat,
    this.lng,
    this.heading,
    this.recordedAt,
    this.lastSeenAt,
    this.battery,
    this.sessionId,
    required this.status,
  });

  LatLng? get latLng => (lat != null && lng != null) ? LatLng(lat!, lng!) : null;

  factory StaffInfo.fromJson(Map<String, dynamic> j) => StaffInfo(
        id: j['id'] as int,
        name: j['name'] as String,
        username: j['username'] as String,
        isActive: j['is_active'] == true,
        lat: _d(j['lat']),
        lng: _d(j['lng']),
        heading: _d(j['heading']),
        recordedAt: _dt(j['recorded_at']),
        lastSeenAt: _dt(j['last_seen_at']),
        battery: (j['battery'] as num?)?.toInt(),
        sessionId: (j['session_id'] as num?)?.toInt(),
        status: (j['status'] ?? 'off_duty') as String,
      );
}

class TrackPoint {
  final double lat;
  final double lng;
  final double? accuracy;
  final double? speed; // m/s
  final double? heading;
  final DateTime recordedAt;

  TrackPoint({
    required this.lat,
    required this.lng,
    this.accuracy,
    this.speed,
    this.heading,
    required this.recordedAt,
  });

  LatLng get latLng => LatLng(lat, lng);

  factory TrackPoint.fromJson(Map<String, dynamic> j) => TrackPoint(
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
        accuracy: _d(j['accuracy']),
        speed: _d(j['speed']),
        heading: _d(j['heading']),
        recordedAt: _dt(j['recorded_at'])!,
      );
}

class WorkSession {
  final int id;
  final DateTime clockInAt;
  final DateTime? clockOutAt;
  final double? startLat;
  final double? startLng;
  final double? endLat;
  final double? endLng;
  final String? startPlace;
  final String? endPlace;
  WorkSession({
    required this.id,
    required this.clockInAt,
    this.clockOutAt,
    this.startLat,
    this.startLng,
    this.endLat,
    this.endLng,
    this.startPlace,
    this.endPlace,
  });

  bool get hasStart => startLat != null && startLng != null;
  bool get hasEnd => endLat != null && endLng != null;

  factory WorkSession.fromJson(Map<String, dynamic> j) => WorkSession(
        id: j['id'] as int,
        clockInAt: _dt(j['clock_in_at'])!,
        clockOutAt: _dt(j['clock_out_at']),
        startLat: _d(j['start_lat']),
        startLng: _d(j['start_lng']),
        endLat: _d(j['end_lat']),
        endLng: _d(j['end_lng']),
        startPlace: j['start_place'] as String?,
        endPlace: j['end_place'] as String?,
      );
}
