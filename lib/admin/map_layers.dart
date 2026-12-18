import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../core/config.dart';
import '../core/theme.dart';

const _osm = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const _esriImagery =
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
const _esriLabels =
    'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}';

/// Base map: normal street map, or satellite imagery with place/road labels on top.
List<Widget> baseMapLayers(bool satellite) {
  if (!satellite) {
    return [
      TileLayer(urlTemplate: _osm, userAgentPackageName: AppConfig.userAgentPackage),
    ];
  }
  return [
    TileLayer(
      urlTemplate: _esriImagery,
      userAgentPackageName: AppConfig.userAgentPackage,
      maxNativeZoom: 19,
    ),
    TileLayer(
      urlTemplate: _esriLabels,
      userAgentPackageName: AppConfig.userAgentPackage,
      maxNativeZoom: 19,
    ),
  ];
}

/// The credit (i) icon, lifted by [bottom] so it stays above the bottom card.
Widget mapAttribution(bool satellite, double bottom) => Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: RichAttributionWidget(
        alignment: AttributionAlignment.bottomLeft,
        attributions: [
          TextSourceAttribution(
            satellite ? 'Esri, Maxar, Earthstar Geographics' : 'OpenStreetMap contributors',
          ),
        ],
      ),
    );

/// Round button that switches between street map and satellite.
class MapTypeButton extends StatelessWidget {
  final bool satellite;
  final VoidCallback onPressed;
  const MapTypeButton({super.key, required this.satellite, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.small(
      heroTag: null,
      onPressed: onPressed,
      tooltip: satellite ? 'Street map' : 'Satellite',
      backgroundColor: const Color(0xE60B1210),
      foregroundColor: AppColors.accent,
      child: Icon(satellite ? Icons.map_rounded : Icons.satellite_alt_rounded),
    );
  }
}
