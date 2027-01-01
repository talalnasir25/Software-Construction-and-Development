import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/location_sharing.dart';
import '../../data/map_client.dart';
import '../../domain/account.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../screens/ride_map_screen.dart';
import 'common.dart';

/// The free map of OpenStreetMap. Its rules: say who made it, name the app, keep loaded
/// pictures on the phone (flutter_map does that), and never load whole areas in advance.
/// https://operations.osmfoundation.org/policies/tiles/
class RideMapView extends StatefulWidget {
  const RideMapView(this.details, {super.key, this.canMove = false});

  final RideDetails details;

  /// False: a small picture that always shows everything. True: the user can move and zoom it.
  final bool canMove;

  /// Tests put pictures of their own here, so they need no internet.
  @visibleForTesting
  static TileProvider Function()? testTiles;

  static final _client = MapClient();

  @override
  State<RideMapView> createState() => _RideMapViewState();
}

class _RideMapViewState extends State<RideMapView> {
  final _controller = MapController();
  final _tiles = RideMapView.testTiles?.call() ?? NetworkTileProvider(httpClient: RideMapView._client);

  Ride get _ride => widget.details.ride;
  RideMap get _map => widget.details.map!;

  /// What matters now: first the way of the driver to the pickup, then the way to the drop-off.
  List<LatLng> get _points => switch ((_map.driver, _ride.status)) {
        (final driver?, RideStatus.accepted) => [driver, _map.pickup],
        (final driver?, _) => [driver, _map.dropoff],
        _ => [_map.pickup, _map.dropoff],
      };

  CameraFit get _fit => CameraFit.coordinates(coordinates: _points, padding: const EdgeInsets.all(48), maxZoom: 16);

  @override
  void didUpdateWidget(RideMapView old) {
    super.didUpdateWidget(old);
    final before = old.details.map!;
    final isNew = (before.driver == null) != (_map.driver == null) || old.details.ride.status != _ride.status;
    // A map that the user has moved stays where it is, until there is something new to see.
    if (isNew || (!widget.canMove && before.driver != _map.driver)) _showAll();
  }

  void _showAll() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.fitCamera(_fit);
      });

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tiles = TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'carp-ride-app',
      maxNativeZoom: 19,
      tileProvider: _tiles,
      // By itself, a picture that did not arrive leaves a hole in the map for good.
      errorTileCallback: (tile, error, _) {
        final isRefused = error is NetworkImageLoadException && error.statusCode < 500;
        if (!isRefused) Timer(const Duration(seconds: 5), tile.load);
      },
    );
    final map = LayoutBuilder(builder: (context, constraints) {
      // flutter_map could find the start by itself, but then it first loads the pictures of a wrong zoom level.
      final start = _fit.fit(MapCamera(
        crs: const Epsg3857(), center: _points.first, zoom: 13, rotation: 0, nonRotatedSize: constraints.biggest,
      ));
      return FlutterMap(
        mapController: _controller,
        options: MapOptions(
          initialCenter: start.center,
          initialZoom: start.zoom,
          minZoom: 5,
          maxZoom: 19,
          backgroundColor: context.colors.surfaceContainer,
          interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
        ),
        children: [
          if (isDark) darkModeTilesContainerBuilder(context, tiles) else tiles,
          PolylineLayer(polylines: [
            Polyline(
              points: [_map.pickup, _map.dropoff],
              color: context.colors.primary,
              strokeWidth: 3,
              pattern: const StrokePattern.dotted(spacingFactor: 2.5),
            ),
          ]),
          MarkerLayer(markers: [
            Marker(
              point: _map.pickup,
              child: _Pin(Icons.trip_origin, color: context.colors.primary, label: 'Pickup'),
            ),
            Marker(
              point: _map.dropoff,
              child: _Pin(Icons.location_on, color: context.palette.highlight, label: 'Drop-off'),
            ),
            if (_map.driver case final driver?)
              Marker(
                point: driver,
                width: 44,
                height: 44,
                child: _Pin(vehicleIcon(_ride.vehicleType), color: context.palette.success, label: 'Driver', isFilled: true),
              ),
          ]),
        ],
      );
    });
    return Stack(children: [
      Positioned.fill(child: widget.canMove ? map : IgnorePointer(child: map)),
      const Align(alignment: Alignment.bottomRight, child: _Credit()),
      if (widget.canMove)
        Positioned(
          top: Gap.m,
          right: Gap.m,
          child: FloatingActionButton.small(
            heroTag: null,
            tooltip: 'Show everything',
            onPressed: _showAll,
            child: const Icon(Icons.center_focus_strong),
          ),
        ),
    ]);
  }
}

class _Pin extends StatelessWidget {
  const _Pin(this.icon, {required this.color, required this.label, this.isFilled = false});

  final IconData icon;
  final Color color;
  final String label;
  final bool isFilled;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isFilled ? color : context.palette.card,
            shape: BoxShape.circle,
            border: Border.all(color: isFilled ? context.palette.card : color, width: 2),
          ),
          child: Icon(icon, size: isFilled ? 24 : 18, color: isFilled ? context.colors.onTertiary : color),
        ),
      );
}

/// OpenStreetMap asks for this line on every map.
class _Credit extends StatelessWidget {
  const _Credit();

  @override
  Widget build(BuildContext context) => Material(
        color: context.palette.card.withValues(alpha: 0.85),
        child: InkWell(
          onTap: () => launchUrl(Uri.parse('https://www.openstreetmap.org/copyright'), mode: LaunchMode.externalApplication),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: Text('© OpenStreetMap contributors', style: Theme.of(context).textTheme.labelSmall),
          ),
        ),
      );
}

/// The map on the ride page, with one line about the driver. A tap opens it on the full screen.
class RideMapCard extends StatelessWidget {
  const RideMapCard(this.details, {super.key, required this.role});

  final RideDetails details;
  final Role role;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: 200,
            child: Stack(children: [
              Positioned.fill(
                child: Semantics(
                  button: true,
                  label: 'Open the map',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => RideMapScreen.open(context, details.ride.id),
                    child: RideMapView(details),
                  ),
                ),
              ),
              Positioned(
                top: Gap.s,
                right: Gap.s,
                child: IgnorePointer(
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: context.palette.card,
                    child: Icon(Icons.open_in_full, size: 16, color: context.colors.primary),
                  ),
                ),
              ),
            ]),
          ),
          RideMapInfo(details, role: role),
        ]),
      );
}

/// Where the driver is, or for the driver: whether the rider can see it.
class RideMapInfo extends StatelessWidget {
  const RideMapInfo(this.details, {super.key, required this.role});

  final RideDetails details;
  final Role role;

  @override
  Widget build(BuildContext context) {
    final map = details.map!;
    if (role == Role.driver && map.isLive) {
      final sharing = AppScope.read(context).sharing;
      return ValueListenableBuilder(valueListenable: sharing.state, builder: (_, state, _) => _DriverInfo(sharing, state));
    }
    final text = _text(map);
    return text == null ? const SizedBox() : _InfoLine(map.driver == null ? Icons.schedule : Icons.near_me, text);
  }

  String? _text(RideMap map) {
    final ride = details.ride;
    if (!map.isLive) {
      if (ride.status != RideStatus.accepted || ride.pickupAt.isBefore(DateTime.now())) return null;
      final minutes = map.minutesBeforePickup;
      final when = minutes == 60 ? '1 hour' : '$minutes minutes';
      return switch (role) {
        Role.driver => 'From $when before the pickup, the rider can see where you are.',
        Role.rider => 'From $when before the pickup, you can see your driver here.',
        Role.admin => null,
      };
    }
    final driver = map.driver;
    if (driver == null) return "The driver's position is not there yet.";
    final (goal, name) = ride.status == RideStatus.accepted ? (map.pickup, 'pickup') : (map.dropoff, 'drop-off');
    final meters = const Distance().as(LengthUnit.Meter, driver, goal);
    final far = meters < 100 ? 'at the $name' : '${(meters / 1000).toStringAsFixed(1)} km from the $name';
    final seconds = map.secondsAgo;
    final age = seconds < 30 ? '' : ' (${seconds < 90 ? '1 minute' : '${(seconds / 60).round()} minutes'} ago)';
    return '${ride.driver?.name ?? 'The driver'} is $far$age.';
  }
}

class _DriverInfo extends StatelessWidget {
  const _DriverInfo(this.sharing, this.state);

  final LocationSharing sharing;
  final SharingState state;

  @override
  Widget build(BuildContext context) {
    if (state == SharingState.sharing) {
      return const _InfoLine(Icons.near_me, 'The rider can see where you are until the ride ends.');
    }
    final (text, label) = switch (state) {
      SharingState.gpsOff => ('The location is switched off on this phone.', 'Switch it on'),
      SharingState.blocked => ('Carp may not use your location. You can allow it in the settings.', 'Open settings'),
      _ => ("The rider can't see where you are yet. Carp shares it only until the ride ends.", 'Share my location'),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _InfoLine(Icons.location_off_outlined, text),
      Padding(
        padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.m),
        child: BusyButton(label: label, icon: Icons.near_me_outlined, outlined: true, onPressed: () => sharing.check(ask: true)),
      ),
    ]);
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(Gap.m),
        child: Row(children: [
          Icon(icon, size: 20, color: context.colors.primary),
          const SizedBox(width: Gap.m),
          Expanded(child: Text(text)),
        ]),
      );
}
