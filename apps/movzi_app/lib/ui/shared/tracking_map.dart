import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/job.dart';
import '../../data/models/zone.dart';

/// The coordinate for a zone id, or null when the zones have not loaded or the
/// id is not in the table. Both screens call this and omit the marker rather
/// than inventing a point.
LatLng? zoneLatLng(List<Zone>? zones, String? zoneId) {
  if (zones == null || zoneId == null) {
    return null;
  }
  for (final Zone zone in zones) {
    if (zone.id == zoneId) {
      return LatLng(zone.lat, zone.lng);
    }
  }
  return null;
}

/// The map on the shipper's tracking screen: pickup, drop-off, and the
/// driver's line so far.
///
/// Tiles come from OpenStreetMap, which needs no key: v1 has no real map
/// credentials, and a blank grey box would be worse than a plain map. The
/// attribution is required by the tile policy and is shown, not buried.
class TrackingMap extends StatelessWidget {
  const TrackingMap({
    required this.track,
    this.pickup,
    this.dropoff,
    this.height = 240,
    this.driverPosition,
    super.key,
  });

  final List<JobLocation> track;
  final LatLng? pickup;
  final LatLng? dropoff;
  final LatLng? driverPosition;
  final double height;

  @override
  Widget build(BuildContext context) {
    final LatLng center = driverPosition ??
        (track.isNotEmpty
            ? LatLng(track.last.lat, track.last.lng)
            : (pickup ?? dropoff ?? const LatLng(30.0444, 31.2357)));

    final List<LatLng> line = track
        .map((JobLocation point) => LatLng(point.lat, point.lng))
        .toList(growable: false);

    // Every point the map is meant to show. With two or more of them the camera fits all
    // of them: at a fixed zoom the second pin sat off the edge and only appeared after a
    // pan, which on the wizard's two-zone map looked like a missing destination.
    final List<LatLng> points = <LatLng>[
      ...line,
      if (pickup != null) pickup!,
      if (dropoff != null) dropoff!,
      if (driverPosition != null) driverPosition!,
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: SizedBox(
        height: height,
        child: Stack(
          children: <Widget>[
            FlutterMap(
              options: MapOptions(
                initialCenter: center,
                initialZoom: 12.5,
                // Ignored when there is nothing to fit, which is when initialCenter and
                // initialZoom above are used instead.
                initialCameraFit: points.length > 1
                    ? CameraFit.bounds(
                        bounds: LatLngBounds.fromPoints(points),
                        padding: const EdgeInsets.all(28),
                      )
                    : null,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.drag |
                      InteractiveFlag.pinchZoom |
                      InteractiveFlag.doubleTapZoom,
                ),
              ),
              children: <Widget>[
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.movzi.app',
                  maxZoom: 19,
                ),
                if (line.length > 1)
                  PolylineLayer(
                    polylines: <Polyline>[
                      Polyline(
                        points: line,
                        strokeWidth: 4,
                        color: AppColors.deepGreen,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: <Marker>[
                    if (pickup != null)
                      Marker(
                        point: pickup!,
                        width: 34,
                        height: 34,
                        child: const _Pin(
                          icon: Icons.trip_origin_rounded,
                          color: AppColors.deepGreen,
                        ),
                      ),
                    if (dropoff != null)
                      Marker(
                        point: dropoff!,
                        width: 34,
                        height: 34,
                        child: const _Pin(
                          icon: Icons.place_rounded,
                          color: AppColors.danger,
                        ),
                      ),
                    if (driverPosition != null)
                      Marker(
                        point: driverPosition!,
                        width: 38,
                        height: 38,
                        child: const _Pin(
                          icon: Icons.local_shipping_rounded,
                          color: AppColors.deepGreen,
                          filled: true,
                        ),
                      ),
                  ],
                ),
                // OSM's tile usage policy requires the credit to be visible on the
                // map itself. RichAttributionWidget keeps the text inside a popup
                // behind a button, so this uses the always-visible variant and
                // links the credit to the copyright page.
                SimpleAttributionWidget(
                  source: const Text('OpenStreetMap contributors'),
                  onTap: () => launchUrl(
                    Uri.parse('https://www.openstreetmap.org/copyright'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ],
            ),
            Positioned(
              left: AppSpacing.xs,
              top: AppSpacing.xs,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(Icons.circle, size: 8, color: AppColors.success),
                    const SizedBox(width: 4),
                    Text(
                      '${track.length}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.icon, required this.color, this.filled = false});

  final IconData icon;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: filled ? color : AppColors.surface,
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 2),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x220B3D2E), blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Icon(icon, size: 18, color: filled ? AppColors.lime : color),
    );
  }
}
