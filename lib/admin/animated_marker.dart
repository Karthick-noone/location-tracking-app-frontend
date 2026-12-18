import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../core/theme.dart';

/// Glides a position from where it is now to the new one (never teleports).
class MarkerGlide {
  MarkerGlide(TickerProvider vsync, {Duration duration = const Duration(milliseconds: 1000)})
      : _c = AnimationController(vsync: vsync, duration: duration);

  final AnimationController _c;
  LatLng _from = const LatLng(0, 0);
  LatLng _to = const LatLng(0, 0);

  Listenable get listenable => _c;

  LatLng get current => LatLng(
        _from.latitude + (_to.latitude - _from.latitude) * _c.value,
        _from.longitude + (_to.longitude - _from.longitude) * _c.value,
      );

  /// Jump straight to a position (first fix, or backfilled old points).
  void snap(LatLng p) {
    _c.stop();
    _from = p;
    _to = p;
    _c.value = 1;
  }

  /// Continue from the marker's current spot to the new one.
  void glideTo(LatLng p) {
    _from = current;
    _to = p;
    _c.forward(from: 0);
  }

  void dispose() => _c.dispose();
}

/// Navigation arrow with a pulsing ring, rotated by heading.
class StaffMarkerView extends StatefulWidget {
  final double turns; // rotation in full turns
  final Color color;
  const StaffMarkerView({super.key, required this.turns, this.color = AppColors.accent});

  @override
  State<StaffMarkerView> createState() => _StaffMarkerViewState();
}

class _StaffMarkerViewState extends State<StaffMarkerView> with SingleTickerProviderStateMixin {
  late final AnimationController _p =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _p.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        AnimatedBuilder(
          animation: _p,
          builder: (_, __) => Container(
            width: 30 + 46 * _p.value,
            height: 30 + 46 * _p.value,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color.withOpacity(0.35 * (1 - _p.value)),
            ),
          ),
        ),
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 8)],
          ),
        ),
        AnimatedRotation(
          turns: widget.turns,
          duration: const Duration(milliseconds: 600),
          child: const Icon(Icons.navigation_rounded, size: 20, color: Colors.black),
        ),
      ],
    );
  }
}
