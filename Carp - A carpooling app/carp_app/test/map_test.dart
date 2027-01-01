// The live map, with a pretend GPS and without internet.

import 'dart:async';
import 'dart:io';

import 'package:carp_app/data/map_client.dart';
import 'package:carp_app/data/push.dart';
import 'package:carp_app/theme/app_theme.dart';
import 'package:carp_app/ui/widgets/common.dart';
import 'package:carp_app/ui/widgets/ride_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

class FakeGps extends GeolocatorPlatform {
  bool isOn = true;
  LocationPermission permission = LocationPermission.denied;
  LocationPermission answer = LocationPermission.whileInUse;
  int questions = 0;
  int openedSettings = 0;
  bool googleRefuses = false; // its setting "Location Accuracy" is off
  final usedGoogle = <bool>[];
  StreamController<Position>? positions;

  bool get isRunning => positions?.hasListener ?? false;

  @override
  Future<bool> isLocationServiceEnabled() async => isOn;
  @override
  Future<LocationPermission> checkPermission() async => permission;
  @override
  Future<LocationPermission> requestPermission() async {
    questions++;
    return permission = answer;
  }

  @override
  Future<bool> openAppSettings() async => ++openedSettings > 0;
  @override
  Future<bool> openLocationSettings() async => ++openedSettings > 0;
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    usedGoogle.add(!(locationSettings! as AndroidSettings).forceLocationManager);
    final stream = positions = StreamController();
    if (!isOn || (googleRefuses && usedGoogle.last)) stream.addError(const LocationServiceDisabledException());
    return stream.stream;
  }

  void moveTo(double latitude, double longitude) => positions!.add(Position(
        latitude: latitude, longitude: longitude, timestamp: DateTime.now(), accuracy: 5, altitude: 0, altitudeAccuracy: 0,
        heading: 0, headingAccuracy: 0, speed: 0, speedAccuracy: 0,
      ));
}

final soon = DateTime.now().add(const Duration(minutes: 20)).toUtc().toIso8601String();

Json details(String status, Json map, {String? pickupAt}) => {
      'ride': {...ride(status), 'pickupAt': pickupAt ?? soon},
      'events': [{'from': null, 'status': 'requested', 'at': tomorrow}], 'cancelFeeNow': 0, 'map': map,
    };

void main() {
  late FakeGps gps;
  setUpAll(loadFonts);
  setUp(() {
    GeolocatorPlatform.instance = gps = FakeGps();
    RideMapView.testTiles = TestTiles.new;
  });

  Future<void> openRide(WidgetTester tester, Backend backend, String role) async {
    final app = await startApp(tester, backend, role: role);
    app.tapped.value = const PushTap(rideId: 9);
    await tester.pumpAndSettle();
  }

  /// The tiles are real files, which only load outside of the pretend time of a test.
  Future<void> takeMapPicture(WidgetTester tester, String name) async {
    if (Platform.environment['CARP_PICTURES'] == null) return;
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await takePicture(tester, name);
  }

  testWidgets('rider: sees the driver come closer, also on the full screen', (tester) async {
    var map = rideMap(isLive: true, driver: (33.5747, 73.1430));
    final backend = Backend({'GET /rides/9': (Json _) => details('accepted', map)});
    await openRide(tester, backend, 'rider');
    expect(find.text('Kashif Gill is 1.9 km from the pickup.'), findsOneWidget);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    await takeMapPicture(tester, 'map-card');

    map = rideMap(isLive: true, driver: (33.5599, 73.1531), secondsAgo: 130);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Kashif Gill is at the pickup (2 minutes ago).'), findsOneWidget);

    await tester.tap(find.byType(RideMapView), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Map'), findsOneWidget);
    map = rideMap(isLive: true, driver: (33.5747, 73.1430));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Show everything'));
    await tester.pumpAndSettle();
    await takeMapPicture(tester, 'map-full');
    await tester.drag(find.byType(FlutterMap), const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a map that the rider moved stays there when the driver moves', (tester) async {
    var map = rideMap(isLive: true, driver: (33.60, 73.15));
    await openRide(tester, Backend({'GET /rides/9': (Json _) => details('started', map)}), 'rider');
    expect(find.textContaining('km from the drop-off.'), findsOneWidget);
    await tester.tap(find.byType(RideMapView), warnIfMissed: false);
    await tester.pumpAndSettle();
    final camera = MapCamera.of(tester.element(find.byType(TileLayer)));
    await tester.drag(find.byType(FlutterMap), const Offset(-80, 0));
    await tester.pumpAndSettle();
    final moved = MapCamera.of(tester.element(find.byType(TileLayer))).center;
    expect(moved, isNot(camera.center));
    map = rideMap(isLive: true, driver: (33.61, 73.15));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(MapCamera.of(tester.element(find.byType(TileLayer))).center, moved);
  });

  testWidgets('long before the pickup the map only shows the route', (tester) async {
    await openRide(tester, Backend({'GET /rides/9': details('accepted', rideMap(), pickupAt: tomorrow)}), 'rider');
    expect(find.text('From 1 hour before the pickup, you can see your driver here.'), findsOneWidget);
    expect(find.byIcon(Icons.trip_origin), findsWidgets);
  });

  testWidgets('a map picture that gets lost or stuck is asked for again', (tester) async {
    final asked = <String, int>{};
    RideMapView.testTiles = () => NetworkTileProvider(
          cachingProvider: const DisabledMapCachingProvider(),
          httpClient: MapClient(MockClient((request) async {
            final times = asked.update(request.url.path, (times) => times + 1, ifAbsent: () => 1);
            if (times == 1) throw http.ClientException('No connection');
            if (times == 2) await Completer<void>().future; // never ends
            return http.Response.bytes(TileProvider.transparentImage, 200);
          })),
        );
    await openRide(tester, Backend({'GET /rides/9': details('started', rideMap(isLive: true, driver: (33.60, 73.15)))}), 'rider');
    expect(asked.values.toSet(), {1});
    expect({for (final path in asked.keys) path.split('/')[1]}.length, 1, reason: 'only one zoom level is loaded');
    await tester.pump(const Duration(seconds: 5));
    expect(asked.values.toSet(), {2});
    await tester.pump(const Duration(seconds: 10)); // now it counts as lost
    await tester.pump(const Duration(seconds: 5));
    expect(asked.values.toSet(), {3});
    await tester.pump(const Duration(seconds: 30));
    expect(asked.values.toSet(), {3});
  });

  testWidgets('dark mode', (tester) async {
    final app = await startApp(tester, Backend({'GET /rides/9': details('started', rideMap(isLive: true, driver: (33.60, 73.15)))}), role: 'rider');
    await tester.tap(find.byType(ThemeToggleButton));
    await tester.pumpAndSettle();
    app.tapped.value = const PushTap(rideId: 9);
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.byType(RideMapView))).brightness, Brightness.dark);
    expect(tester.element(find.byType(RideMapView)).palette.card, CarpPalette.dark.card);
    await takeMapPicture(tester, 'map-dark');
  });

  group('driver', () {
    late Backend backend;
    var isLive = true;
    setUp(() {
      isLive = true;
      backend = Backend({
        'GET /rides/9': (Json _) => details('accepted', rideMap(isLive: isLive)),
        'GET /driver/live': (Json _) => {'live': isLive},
        'PUT /driver/position': (Json _) => {'live': isLive},
      });
    });

    testWidgets('is only asked after a tap, then the position is sent until the ride ends', (tester) async {
      await openRide(tester, backend, 'driver');
      expect((gps.questions, gps.isRunning), (0, false));
      await takeMapPicture(tester, 'map-driver');
      await tester.tap(find.text('Share my location'));
      await tester.pumpAndSettle();
      expect((gps.questions, gps.isRunning), (1, true));
      expect(find.text('The rider can see where you are until the ride ends.'), findsOneWidget);
      gps.moveTo(33.57, 73.14);
      await tester.pumpAndSettle();
      expect(backend.bodiesOf('PUT /driver/position').single, {'latitude': 33.57, 'longitude': 73.14});

      isLive = false;
      gps.moveTo(33.58, 73.14);
      await tester.pumpAndSettle();
      expect(gps.isRunning, isFalse);
    });

    testWidgets('who allowed it before does not have to tap again', (tester) async {
      gps.permission = LocationPermission.whileInUse;
      isLive = false;
      final app = await startApp(tester, backend, role: 'driver');
      expect(gps.isRunning, isFalse);
      isLive = true;
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect((gps.questions, gps.isRunning), (0, true));

      await app.logout();
      await tester.pumpAndSettle();
      expect(gps.isRunning, isFalse, reason: 'nothing is shared after the logout');
    });

    testWidgets("if Google's location service refuses, Android's own takes over", (tester) async {
      gps.googleRefuses = true;
      await openRide(tester, backend, 'driver');
      await tester.tap(find.text('Share my location'));
      await tester.pumpAndSettle();
      expect(gps.usedGoogle, [true, false]);
      expect(gps.isRunning, isTrue);
      gps.moveTo(33.57, 73.14);
      await tester.pumpAndSettle();
      expect(backend.bodiesOf('PUT /driver/position').length, 1);

      // Now the driver switches the location off, and later on again.
      gps.isOn = false;
      gps.positions!.addError(const LocationServiceDisabledException());
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(find.text('Switch it on'), findsOneWidget);
      expect(gps.isRunning, isFalse);
      gps.isOn = true;
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(gps.usedGoogle, [true, false, true, false]);
      expect(gps.isRunning, isTrue);
    });

    testWidgets('a "no" is respected, and the settings are one tap away', (tester) async {
      gps.answer = LocationPermission.deniedForever;
      await openRide(tester, backend, 'driver');
      await tester.tap(find.text('Share my location'));
      await tester.pumpAndSettle();
      expect((gps.questions, gps.openedSettings, gps.isRunning), (1, 0, false));
      gps.permission = LocationPermission.denied; // what Android really says afterwards
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(gps.questions, 1);
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      expect(gps.openedSettings, 1);
    });

    testWidgets('a switched off location is explained', (tester) async {
      gps.isOn = false;
      await openRide(tester, backend, 'driver');
      await tester.tap(find.text('Switch it on'));
      await tester.pumpAndSettle();
      expect((gps.openedSettings, gps.isRunning), (1, false));
    });
  });

  tearDownAll(() {
    if (Platform.environment['CARP_PICTURES'] case final folder?) File('$folder/tiles.txt').writeAsStringSync(TestTiles.asked.join('\n'));
  });
}
