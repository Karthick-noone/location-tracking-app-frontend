import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/place_resolver.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../widgets/glass_card.dart';
import 'map_layers.dart';

class RouteHistoryScreen extends StatefulWidget {
  final StaffInfo staff;
  const RouteHistoryScreen({super.key, required this.staff});

  @override
  State<RouteHistoryScreen> createState() => _RouteHistoryScreenState();
}

class _RouteHistoryScreenState extends State<RouteHistoryScreen> {
  late Future<List<WorkSession>> _f = ApiClient.I.sessions(widget.staff.id);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.staff.name} - history')),
      body: FutureBuilder<List<WorkSession>>(
        future: _f,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(ApiClient.errorMessage(snap.error!)),
                TextButton(
                  onPressed: () => setState(() => _f = ApiClient.I.sessions(widget.staff.id)),
                  child: const Text('Retry'),
                ),
              ]),
            );
          }
          final list = snap.data!;
          if (list.isEmpty) return const Center(child: Text('No sessions yet'));
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final s = list[i];
              final end = s.clockOutAt;
              final dur = (end ?? DateTime.now().toUtc()).difference(s.clockInAt);
              return GlassCard(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => RouteMapScreen(staff: widget.staff, session: s)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.route_rounded, color: AppColors.accent),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(fmtDateTime(s.clockInAt),
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 3),
                          Text(
                            end == null ? 'In progress' : 'Until ${fmtDateTime(end)}',
                            style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12.5),
                          ),
                          if (s.hasStart) ...[
                            const SizedBox(height: 8),
                            PlaceLine(
                              icon: Icons.trip_origin_rounded,
                              color: Colors.greenAccent,
                              lat: s.startLat,
                              lng: s.startLng,
                              known: s.startPlace,
                            ),
                          ],
                          if (s.hasEnd && (s.endLat != s.startLat || s.endLng != s.startLng)) ...[
                            const SizedBox(height: 4),
                            PlaceLine(
                              icon: Icons.location_on_rounded,
                              color: end == null ? AppColors.accent : Colors.redAccent,
                              lat: s.endLat,
                              lng: s.endLng,
                              known: s.endPlace,
                            ),
                          ],
                        ],
                      ),
                    ),
                    Text(fmtDuration(dur),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// One line "icon + place name". Uses the name the server already sent,
/// otherwise asks for it (queued, one at a time) and fades it in.
class PlaceLine extends StatefulWidget {
  final IconData icon;
  final Color color;
  final double? lat;
  final double? lng;
  final String? known;
  final double fontSize;
  const PlaceLine({
    super.key,
    required this.icon,
    required this.color,
    required this.lat,
    required this.lng,
    this.known,
    this.fontSize = 12.5,
  });

  @override
  State<PlaceLine> createState() => _PlaceLineState();
}

class _PlaceLineState extends State<PlaceLine> {
  String? _name;

  @override
  void initState() {
    super.initState();
    PlaceResolver.remember(widget.lat, widget.lng, widget.known);
    _name = widget.known ?? PlaceResolver.peek(widget.lat, widget.lng);
    if (_name == null) {
      PlaceResolver.resolve(widget.lat, widget.lng).then((v) {
        if (mounted && v != null) setState(() => _name = v);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(widget.icon, size: 14, color: widget.color),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Text(
              _name ?? 'Finding location name...',
              key: ValueKey(_name),
              softWrap: true, // full name, wraps instead of "..."
              style: TextStyle(
                height: 1.25,
                fontSize: widget.fontSize,
                fontWeight: FontWeight.w500,
                color: Colors.white.withOpacity(_name == null ? 0.6 : 0.95),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class RouteMapScreen extends StatefulWidget {
  final StaffInfo staff;
  final WorkSession session;
  const RouteMapScreen({super.key, required this.staff, required this.session});

  @override
  State<RouteMapScreen> createState() => _RouteMapScreenState();
}

class _RouteMapScreenState extends State<RouteMapScreen> {
  late final Future<List<TrackPoint>> _f =
      ApiClient.I.route(widget.staff.id, widget.session.id);
  bool _satellite = false;

  double _km(List<LatLng> pts) {
    const d = Distance();
    var m = 0.0;
    for (var i = 1; i < pts.length; i++) {
      m += d(pts[i - 1], pts[i]);
    }
    return m / 1000;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 88,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(fmtDateTime(widget.session.clockInAt)),
            const SizedBox(height: 2),
            if (widget.session.hasStart)
              PlaceLine(
                icon: Icons.place_rounded,
                color: AppColors.accent,
                lat: widget.session.startLat,
                lng: widget.session.startLng,
                known: widget.session.startPlace,
                fontSize: 12.5,
              ),
          ],
        ),
      ),
      body: FutureBuilder<List<TrackPoint>>(
        future: _f,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) return Center(child: Text(ApiClient.errorMessage(snap.error!)));
          final pts = snap.data!.map((p) => p.latLng).toList();
          if (pts.isEmpty) return const Center(child: Text('No location points in this session'));

          return Stack(
            children: [
              FlutterMap(
                options: MapOptions(
                  initialCenter: pts.first,
                  initialZoom: 16,
                  initialCameraFit: pts.length > 1
                      ? CameraFit.bounds(
                          bounds: LatLngBounds.fromPoints(pts),
                          padding: const EdgeInsets.all(56),
                          maxZoom: 18,
                        )
                      : null,
                ),
                children: [
                  ...baseMapLayers(_satellite),
                  PolylineLayer(polylines: [
                    Polyline(points: pts, strokeWidth: 5, color: AppColors.accent),
                  ]),
                  MarkerLayer(markers: [
                    Marker(
                      point: pts.first,
                      width: 36,
                      height: 36,
                      child: const Icon(Icons.trip_origin_rounded, color: Colors.green, size: 30),
                    ),
                    Marker(
                      point: pts.last,
                      width: 40,
                      height: 40,
                      alignment: Alignment.topCenter,
                      child: const Icon(Icons.location_on_rounded, color: Colors.red, size: 40),
                    ),
                  ]),
                  // Lifted above the bottom card so the (i) icon isn't hidden.
                ],
              ),
              Positioned(
                left: 16,
                bottom: 210, // just above the bottom card
                child: MapTypeButton(
                  satellite: _satellite,
                  onPressed: () => setState(() => _satellite = !_satellite),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: SafeArea(
                  child: GlassCard(
                    // Street map: black card. Satellite: see-through glass.
                    tint: _satellite ? null : const Color(0xE60B1210),
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(color: Colors.white), // plain white, no outline
                      child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PlaceLine(
                          icon: Icons.trip_origin_rounded,
                          color: Colors.greenAccent,
                          lat: pts.first.latitude,
                          lng: pts.first.longitude,
                          known: widget.session.startPlace,
                          fontSize: 13.5,
                        ),
                        const SizedBox(height: 6),
                        PlaceLine(
                          icon: Icons.location_on_rounded,
                          color: Colors.redAccent,
                          lat: pts.last.latitude,
                          lng: pts.last.longitude,
                          known: widget.session.endPlace,
                          fontSize: 13.5,
                        ),
                        const Divider(height: 22),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _stat('Points', '${pts.length}'),
                            _stat('Distance', '${_km(pts).toStringAsFixed(2)} km'),
                            _stat(
                              'Duration',
                              fmtDuration((widget.session.clockOutAt ?? DateTime.now().toUtc())
                                  .difference(widget.session.clockInAt)),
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
          );
        },
      ),
    );
  }

  Widget _stat(String label, String value) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12)),
        ],
      );
}
