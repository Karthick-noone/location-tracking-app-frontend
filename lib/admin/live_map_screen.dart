import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../widgets/glass_card.dart';
import '../widgets/status_chip.dart';
import 'animated_marker.dart';
import 'map_layers.dart';
import 'route_history_screen.dart';

/// Dark, mostly opaque background for small cards drawn over the map.
const Color _mapCardTint = Color(0xE60B1210);
class LiveMapScreen extends StatefulWidget {
  final StaffInfo staff;
  const LiveMapScreen({super.key, required this.staff});

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen> with SingleTickerProviderStateMixin {
  final _map = MapController();
  late final MarkerGlide _glide;
  final List<LatLng> _trail = [];

  Timer? _poll;
  bool _fetching = false;
  bool _mapReady = false;
  bool _hasFix = false;
  bool _follow = true;
  bool _satellite = false;
  String? _error;
  String? _place; // current location name shown in the app bar

  DateTime? _since;
  late StaffInfo _staff;
  TrackPoint? _last;
  double _turns = 0;
  double _headingDeg = 0;
  double _accuracy = 20;

  @override
  void initState() {
    super.initState();
    _staff = widget.staff;
    _glide = MarkerGlide(this);
    _glide.listenable.addListener(_onGlideTick);
    final start = _staff.latLng;
    if (start != null) {
      _glide.snap(start);
      _hasFix = true;
    }
    _fetch();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _fetch());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _glide.listenable.removeListener(_onGlideTick);
    _glide.dispose();
    super.dispose();
  }

  void _onGlideTick() {
    if (_follow && _mapReady && _hasFix) {
      try {
        _map.move(_glide.current, _map.camera.zoom);
      } catch (_) {}
    }
  }

  void _setHeading(double? h) {
    if (h == null || h < 0) return;
    var delta = (h - _headingDeg) % 360;
    if (delta > 180) delta -= 360;
    _turns += delta / 360; // shortest way round, no spinning
    _headingDeg = h;
  }

  Future<void> _fetch() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final r = await ApiClient.I.latest(widget.staff.id, since: _since);
      if (!mounted) return;
      final pts = r.points;

      if (pts.isNotEmpty) {
        for (final p in pts) {
          _trail.add(p.latLng);
        }
        final last = pts.last;
        _since = last.recordedAt;
        final age = DateTime.now().toUtc().difference(last.recordedAt).inSeconds;
        final firstFix = !_hasFix;
        // Old (backfilled) points are drawn on the trail without animation.
        if (firstFix || age > 10) {
          _glide.snap(last.latLng);
        } else {
          _glide.glideTo(last.latLng);
        }
        _setHeading(last.heading);
        _accuracy = (last.accuracy ?? 20).clamp(5, 80).toDouble();
        _last = last;
        _hasFix = true;
        if (firstFix && _mapReady) _map.move(last.latLng, 17);
      } else if (!_hasFix && r.staff?.latLng != null) {
        _glide.snap(r.staff!.latLng!);
        _hasFix = true;
        if (_mapReady) _map.move(r.staff!.latLng!, 17);
      }

      setState(() {
        _staff = r.staff ?? _staff;
        _error = null;
        // Keep the last known name until a new one arrives (no flicker).
        if (r.place != null && r.place!.isNotEmpty) _place = r.place;
      });
    } catch (e) {
      if (mounted) setState(() => _error = ApiClient.errorMessage(e));
    } finally {
      _fetching = false;
    }
  }

  void _recenter() {
    setState(() => _follow = true);
    if (_hasFix && _mapReady) {
      _map.move(_glide.current, math.max(_map.camera.zoom, 16));
    }
  }

  @override
  Widget build(BuildContext context) {
    final speedKmh = (_last?.speed ?? 0) * 3.6;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 88, // room for a full, wrapped location name
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_staff.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(Icons.place_rounded,
                      size: 14, color: AppColors.forStatus(_staff.status)),
                ),
                const SizedBox(width: 3),
                Flexible(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Text(
                      _place ??
                          (_hasFix
                              ? 'Finding location name...'
                              : (_staff.status == 'off_duty' ? 'Off duty' : 'No location yet')),
                      key: ValueKey(_place),
                      softWrap: true, // show the whole name, wrap to next line
                      style: TextStyle(
                          fontSize: 12.5,
                          height: 1.25,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withOpacity(0.8)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Route history',
            icon: const Icon(Icons.history_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => RouteHistoryScreen(staff: _staff)),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _hasFix ? _glide.current : const LatLng(20.5937, 78.9629),
              initialZoom: _hasFix ? 17 : 4.5,
              maxZoom: 19,
              onMapReady: () {
                _mapReady = true;
                if (_hasFix) _map.move(_glide.current, 17);
              },
              onPositionChanged: (cam, hasGesture) {
                if (hasGesture && _follow) setState(() => _follow = false);
              },
            ),
            children: [
              ...baseMapLayers(_satellite),
              PolylineLayer(
                polylines: [
                  Polyline(points: List.of(_trail), strokeWidth: 5, color: AppColors.accent),
                ],
              ),
              if (_hasFix) ...[
                AnimatedBuilder(
                  animation: _glide.listenable,
                  builder: (_, __) => CircleLayer(circles: [
                    CircleMarker(
                      point: _glide.current,
                      radius: _accuracy,
                      useRadiusInMeter: true,
                      color: AppColors.accent.withOpacity(0.12),
                      borderColor: AppColors.accent.withOpacity(0.4),
                      borderStrokeWidth: 1,
                    ),
                  ]),
                ),
                AnimatedBuilder(
                  animation: _glide.listenable,
                  builder: (_, __) => MarkerLayer(markers: [
                    Marker(
                      point: _glide.current,
                      width: 90,
                      height: 90,
                      child: StaffMarkerView(
                        turns: _turns,
                        color: AppColors.forStatus(_staff.status),
                      ),
                    ),
                  ]),
                ),
              ],
            ],
          ),
          if (_error != null)
            Positioned(
              top: 8,
              left: 16,
              right: 16,
              child: GlassCard(
                tint: _mapCardTint,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(children: [
                  const Icon(Icons.wifi_off_rounded, size: 18, color: AppColors.offline),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_error!, style: const TextStyle(fontSize: 13))),
                ]),
              ),
            ),
          // One row above the bottom card: map switcher (left), Recenter (right).
          Positioned(
            left: 16,
            right: 16,
            bottom: 128,
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  MapTypeButton(
                    satellite: _satellite,
                    onPressed: () => setState(() => _satellite = !_satellite),
                  ),
                  const Spacer(),
                  if (!_follow)
                    FloatingActionButton.extended(
                      heroTag: null,
                      onPressed: _recenter,
                      backgroundColor: AppColors.accent,
                      foregroundColor: Colors.black,
                      icon: const Icon(Icons.my_location_rounded),
                      label: const Text('Recenter'),
                    ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: SafeArea(
              child: GlassCard(
                // Street map: black card. Satellite: see-through glass.
                tint: _satellite ? null : _mapCardTint,
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: Colors.white), // plain white, no outline
                  child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: AppColors.forStatus(_staff.status).withOpacity(0.2),
                      child: Text(
                        _staff.name.isNotEmpty ? _staff.name[0].toUpperCase() : '?',
                        style: TextStyle(
                            color: AppColors.forStatus(_staff.status),
                            fontWeight: FontWeight.w800,
                            fontSize: 18),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_staff.name,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          const SizedBox(height: 4),
                          Text(
                            'Last seen ${timeAgo(_staff.lastSeenAt)}',
                            style: const TextStyle(
                                color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        StatusChip(status: _staff.status),
                        const SizedBox(height: 6),
                        Text(
                          [
                            if (_staff.status == 'live') '${speedKmh.toStringAsFixed(0)} km/h',
                            if (_staff.battery != null) '${_staff.battery}%',
                          ].join('  ·  '),
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
