import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/job.dart';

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
                RichAttributionWidget(
                  attributions: <SourceAttribution>[
                    TextSourceAttribution('OpenStreetMap contributors'),
                  ],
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
