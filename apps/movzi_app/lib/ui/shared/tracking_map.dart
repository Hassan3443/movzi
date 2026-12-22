import 'dart:typed_data';

import '../../l10n/app_localizations.dart';
import 'package:movzi_app/core/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/tokens.dart';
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

extension JobMap on Job {
  LatLng? pickupPoint(List<Zone>? zones) => pickupLat != null && pickupLng != null
      ? LatLng(pickupLat!, pickupLng!)
      : zoneLatLng(zones, pickupZoneId);
  LatLng? dropoffPoint(List<Zone>? zones) => dropoffLat != null && dropoffLng != null
      ? LatLng(dropoffLat!, dropoffLng!)
      : zoneLatLng(zones, dropoffZoneId);
}

class TrackingMap extends StatelessWidget {
  const TrackingMap({
    required this.track,
    this.pickup,
    this.dropoff,
    this.height = 240,
    this.driverPosition,
    this.semanticLabel,
    this.onRetry,
    super.key,
  });

  /// Set by the render harness, which has no network. Null in the app, where
  /// the street tiles are the point.
  static TileProvider? debugTileProvider;

  /// Draw flat squares instead of fetching street tiles. For the render
  /// harness only: it has no network, and every failed tile used to log once.
  static void useFlatTiles() => debugTileProvider = _FlatTileProvider();

  /// Render the honest fallback instead of a map. The harness has no tiles, and a
  /// grey rectangle with two pins on it is not a map: it is a hole where a map should
  /// be, which is the single most damaging thing in a screenshot set. The fallback says
  /// what happened and where the two addresses are, and the real app shows it when the
  /// tiles do not arrive.
  static bool debugOffline = false;

  final List<JobLocation> track;
  final LatLng? pickup;
  final LatLng? dropoff;
  final LatLng? driverPosition;
  final double height;

  /// What the map shows, in words. A map is a picture to a screen reader, and a
  /// picture of a route with no description leaves the one thing the screen is
  /// about unread. The caller knows the two addresses; this widget only knows
  /// two points.
  final String? semanticLabel;

  /// What to do when the reader presses «جرّب تاني» on the fallback. Null on a
  /// surface that has no refresh of its own; the button is then not drawn, because
  /// a control that calls nothing is worse than no control.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final driver =
        driverPosition ?? (track.isNotEmpty ? LatLng(track.last.lat, track.last.lng) : null);
    final List<LatLng> line =
        track.map((JobLocation point) => LatLng(point.lat, point.lng)).toList(growable: false);

    // Every point the map is meant to show. With two or more of them the camera fits all
    // of them: at a fixed zoom the second pin sat off the edge and only appeared after a
    // pan, which on the wizard's two-zone map looked like a missing destination.
    final List<LatLng> points = <LatLng>[
      ...line,
      if (pickup != null) pickup!,
      if (dropoff != null) dropoff!,
      if (driverPosition != null) driverPosition!,
    ];

    if (points.isEmpty) return Text(AppLocalizations.of(context).mapMissing);
    if (debugOffline) {
      return _MapFallback(height: height, summary: semanticLabel, onRetry: onRetry);
    }
    final bounds = LatLngBounds.fromPoints(points);

    // Pins and route are drawn against the card, not the screen. A 34pt pin is a
    // quarter of the short home card and only a sixth of the tall tracking map,
    // so the eye went to the pin instead of the trip. Both scale with the map's
    // own height, which the caller already sets.
    final double pin = (height * 0.13).clamp(20.0, 34.0);
    final double routeWidth = (pin * 0.16).clamp(2.5, 5.0);
    final double routeBorder = (pin * 0.06).clamp(1.0, 2.0);
    final double pinIcon = pin * 0.52;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: SizedBox(
        height: height,
        child: Stack(
          children: <Widget>[
            Semantics(
              image: true,
              label: semanticLabel,
              child: FlutterMap(
              // Keyed on the stops, not on the live bounds. The old key was
              // (bounds.southWest, bounds.northEast), and the driver's track is part of
              // those bounds, so every GPS poll changed the key: FlutterMap was torn down
              // and rebuilt, its camera re-fitted and its tiles re-requested, several
              // times a minute on a moving job. Keyed on the two stops, the map is built
              // once per job and the camera fits once; the track and the driver marker
              // are layers inside it, which is what makes them move smoothly.
              key: ValueKey((pickup, dropoff)),
              options: MapOptions(
                initialCenter: driver ?? points.first,
                initialZoom: 12.5,
                // Ignored when there is nothing to fit, which is when initialCenter and
                // initialZoom above are used instead.
                initialCameraFit: points.toSet().length > 1
                    ? CameraFit.bounds(
                        bounds: bounds,
                        maxZoom: 15,
                        // The fit padding is part of the frame, so it scales with
                        // the card too. Fixed 40/56 padding on a 132pt card left
                        // almost no viewport to fit into, and the camera answered
                        // by zooming out until the two stops sat on top of each
                        // other near the middle of a half-country view.
                        padding: EdgeInsets.symmetric(
                            horizontal: pin * 1.6, vertical: pin * 1.4),
                      )
                    : null,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.drag |
                      InteractiveFlag.pinchZoom |
                      InteractiveFlag.doubleTapZoom,
                ),
              ),
              children: <Widget>[
                const _StreetTiles(),
                // No line between the two stops. This app has no road route: the
                // line was a straight chord between two pins, which a customer reads
                // as the way the van will drive and which says nothing true about
                // distance, time or streets. Two pins and the driver's own track,
                // which is a path someone actually walked, are what this map knows.
                if (line.length > 1)
                  PolylineLayer(
                    polylines: <Polyline>[
                      Polyline(
                        points: line,
                        borderColor: AppColors.deepGreen,
                        borderStrokeWidth: routeBorder,
                        strokeWidth: routeWidth,
                        color: AppColors.ink,
                      ),
                    ],
                  ),
                Align(
                    // Inset from the corner: flush against the edge the credit's end ran
                    // into a pickup pin that landed low in the frame.
                    alignment: Alignment.bottomLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6, bottom: 6),
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Material(
                            // Behind the markers and slightly translucent: the
                            // credit stays readable without cutting a pin in half
                            // when a stop lands near the bottom of the card.
                            color: AppColors.surface.withValues(alpha: 0.82),
                            child: InkWell(
                                onTap: () => launchUrl(
                                    Uri.parse('https://www.openstreetmap.org/copyright'),
                                    mode: LaunchMode.externalApplication),
                                child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                                    // Mark and a word, not the full sentence: the long
                                    // form reached across the card into the pin.
                                    child: Text('© OpenStreetMap',
                                        textDirection: TextDirection.ltr,
                                        style: Theme.of(context).textTheme.bodySmall))))))),
                MarkerLayer(
                  markers: <Marker>[
                    if (pickup != null)
                      Marker(
                        point: pickup!,
                        alignment: pickup == dropoff ? Alignment.centerLeft : Alignment.center,
                        width: pin,
                        height: pin,
                        child: _Pin(
                          icon: Icons.trip_origin_rounded,
                          color: AppColors.deepGreen,
                          iconSize: pinIcon,
                          border: routeBorder,
                        ),
                      ),
                    if (dropoff != null)
                      Marker(
                        point: dropoff!,
                        alignment: pickup == dropoff ? Alignment.centerRight : Alignment.center,
                        width: pin,
                        height: pin,
                        child: _Pin(
                          icon: Icons.place_rounded,
                          color: AppColors.deepGreen,
                          filled: true,
                          iconSize: pinIcon,
                          border: routeBorder,
                        ),
                      ),
                    if (driver != null)
                      Marker(
                        point: driver,
                        alignment: driver == pickup || driver == dropoff
                            ? Alignment.topCenter
                            : Alignment.center,
                        width: pin * 1.12,
                        height: pin * 1.12,
                        child: _Pin(
                          icon: Icons.local_shipping_rounded,
                          color: AppColors.deepGreen,
                          filled: true,
                          iconSize: pinIcon,
                          border: routeBorder,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the map shows when it cannot show a map.
///
/// One band: the map is missing, here is the button that asks again. It used to
/// take the whole map panel and print the route inside it, so the customer
/// scrolled past a large green rectangle to reach the address the card below
/// already carried (Hassan, section 10).
class _MapFallback extends StatelessWidget {
  const _MapFallback({required this.height, this.summary, this.onRetry});

  final double height;

  /// The route, for a reader who cannot see the map. Spoken, not printed.
  final String? summary;
  final VoidCallback? onRetry;

  /// Tall enough for a 48 touch target and a line of words, and no taller.
  static const double band = 72;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return Semantics(
      label: summary,
      child: Container(
        height: height < band ? height : band,
        decoration: BoxDecoration(
          // Amber, because a map that will not load is something to be told
          // about, not a selected option: the lime tint read as a positive
          // state (Hassan, section 7).
          color: AppColors.warningTint,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.sm, 0, AppSpacing.xs, 0),
        child: Row(
          children: <Widget>[
            const Icon(Icons.map_outlined, size: AppSpacing.iconMd, color: AppColors.warning),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                l10n.mapUnavailable,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.warning),
              ),
            ),
            if (onRetry != null)
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: AppColors.warning,
                ),
                child: Text(l10n.mapRetry, maxLines: 1),
              ),
          ],
        ),
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({
    required this.icon,
    required this.color,
    required this.iconSize,
    required this.border,
    this.filled = false,
  });

  final IconData icon;
  final Color color;
  final bool filled;

  /// Both come from the map's height, so a pin keeps the same weight relative
  /// to the card whatever the card's size.
  final double iconSize;
  final double border;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: filled ? color : AppColors.surface,
        shape: BoxShape.circle,
        border: Border.all(color: color, width: border),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x220B3D2E), blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Icon(icon, size: iconSize, color: filled ? AppColors.onDark : color),
    );
  }
}

/// A tile provider that never reaches the network.
///
/// The render harness has no network, so every tile request failed and the map
/// library logged one error per tile - eighty lines per screen in the test log,
/// enough to bury a real failure. The screens are still shot with the real
/// layer, the real route and the real pins; only the background squares are a
/// flat colour instead of street tiles.
class _FlatTileProvider extends TileProvider {
  _FlatTileProvider();

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_flatTilePng);
}

/// A 1x1 pixel of the map's own background colour.
final Uint8List _flatTilePng = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53, 0xDE, 0x00, 0x00, 0x00,
  0x0C, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x78, 0xF3, 0xE6, 0x25,
  0x00, 0x05, 0x89, 0x02, 0xC2, 0x12, 0xCF, 0xA9, 0x0A, 0x00, 0x00, 0x00,
  0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

/// Keep stops and GPS visible even when the background tiles fail.
class _StreetTiles extends StatefulWidget {
  const _StreetTiles();
  @override
  State<_StreetTiles> createState() => _StreetTilesState();
}

class _StreetTilesState extends State<_StreetTiles> {
  bool failed = false;
  Key generation = UniqueKey();
  @override
  Widget build(BuildContext context) {
    final key = generation;
    // Once a tile has failed the layer is taken away rather than left in place.
    // A failed tile paints as a red-and-yellow blocky pattern, which on a phone
    // with no signal looked like the map itself was broken; the calm surface and
    // the reload button say the true thing, which is that the tiles did not load.
    return Stack(children: [
      if (!failed)
        TileLayer(
            key: key,
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.movzi.app',
            // The harness swaps this for a flat tile: it has no network, and
            // a failing tile logged once per square drowned the test output.
            tileProvider: TrackingMap.debugTileProvider ??
                NetworkTileProvider(silenceExceptions: true),
            maxZoom: 19,
            // A tile that has failed paints nothing. The library's own error
            // tile is a red box with the exception written on it, and at tile
            // size that reads as a red and yellow mess that looks like the map
            // itself is broken. Skipped here, the card's surface shows through
            // instead, which is the truth: no tile arrived for that square.
            tileBuilder: (context, tileWidget, tile) =>
                tile.loadError ? const SizedBox.shrink() : tileWidget,
            errorTileCallback: (_, error, stack) {
              if (mounted && generation == key && !failed) setState(() => failed = true);
            }),
      if (failed)
        Align(
            alignment: AlignmentDirectional.topStart,
            child: Material(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                child: IconButton(
                    onPressed: () => setState(() {
                          generation = UniqueKey();
                          failed = false;
                        }),
                    icon: const Icon(Icons.cloud_off_rounded),
                    tooltip: AppLocalizations.of(context).reloadMap)))
    ]);
  }
}
