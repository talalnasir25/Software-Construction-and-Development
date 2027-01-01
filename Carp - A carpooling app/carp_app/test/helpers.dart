// Shared by the tests of the screens: the real app with a pretend backend, on a small phone.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:carp_app/data/api_client.dart';
import 'package:carp_app/domain/account.dart';
import 'package:carp_app/main.dart';
import 'package:carp_app/ui/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Json = Map<String, dynamic>;

Json place(int id, String name) => {'id': id, 'name': name, 'area': name, 'city': 'Islamabad'};
final pwd = place(1, 'PWD Housing Society');
final comsats = place(2, 'COMSATS University');
final soan = place(3, 'Soan Garden');

final tomorrow = DateTime.now().add(const Duration(days: 1)).toUtc().toIso8601String();
const vehicle = {'type': 'car', 'model': 'Suzuki Alto', 'color': 'White', 'plate': 'ISB-1001', 'seats': 4};

Json user(String role) => {
      'id': 1, 'name': 'Test Person', 'email': 'test@example.com', 'phone': '0300-0000001', 'role': role, 'isOnline': true,
      if (role == 'driver') 'vehicle': vehicle,
    };

Json offer({bool isFree = true}) => {
      'id': 7, 'pickup': soan, 'dropoff': comsats, 'pickupAt': tomorrow, 'vehicleType': 'car', 'seats': 4, 'distanceKm': 21.4, 'fare': 1220,
      'isFree': isFree, 'pickupKm': 1.3, 'dropoffKm': 0,
      'driver': {'name': 'Kashif Gill', 'phone': isFree ? '0300-0000051' : null, 'rating': {'average': 4.8, 'count': 23}, 'vehicle': vehicle},
    };

Json ride(String status, {Json? ratings}) => {
      'id': 9, 'status': status, 'pickup': soan, 'dropoff': comsats, 'pickupAt': tomorrow, 'passengers': 1, 'vehicleType': 'car',
      'distanceKm': 21.4, 'estimatedFare': 1220, 'finalFare': status == 'completed' ? 1220 : null, 'commission': null, 'cancelFee': 0,
      'cancelReason': null, 'bookedBy': 'ai', 'rider': {'name': 'Ayesha Tariq', 'phone': '0300-0000001'},
      'driver': {'name': 'Kashif Gill', 'phone': '0300-0000051', 'rating': {'average': 4.8, 'count': 23}, 'vehicle': vehicle},
      'ratings': ratings ?? {'byRider': null, 'byDriver': null},
    };

/// The map of a ride from Soan Garden to COMSATS, with the driver at [driver].
Json rideMap({bool isLive = false, (double, double)? driver, int secondsAgo = 3}) => {
      'pickup': {'latitude': 33.5597, 'longitude': 73.1530}, 'dropoff': {'latitude': 33.6518, 'longitude': 73.1566},
      'isLive': isLive, 'minutesBeforePickup': 60,
      'driver': driver == null ? null : {'latitude': driver.$1, 'longitude': driver.$2, 'secondsAgo': secondsAgo},
    };

/// A pretend backend. [answers] maps "GET /rides" to an answer, or to a function that makes one.
class Backend {
  Backend(this.answers);

  final Map<String, Object> answers;
  final List<(String request, Json body)> asked = [];
  final List<(String host, String? login)> logins = []; // which server got to see a login

  late final client = MockClient((request) async {
    final name = '${request.method} ${request.url.path}';
    final body = request.body.isEmpty ? <String, dynamic>{} : jsonDecode(request.body) as Json;
    asked.add((name, body));
    logins.add((request.url.host, request.headers['Authorization']));
    final answer = answers[name] ?? _usual[name];
    final json = answer is Json Function(Json) ? answer(body) : answer;
    if (json == null) return http.Response(jsonEncode({'error': {'code': 'NOT_FOUND', 'message': 'No answer for $name'}}), 404);
    final status = (json as Json).containsKey('error') ? 409 : 200;
    return http.Response.bytes(utf8.encode(jsonEncode(json)), status);
  });

  List<Json> bodiesOf(String request) => [for (final (name, body) in asked) if (name == request) body];

  static final _usual = <String, Json>{
    'GET /config': {
      'vehicles': {'car': {'maxPassengers': 4}, 'bike': {'maxPassengers': 1}},
      'booking': {'minMinutesAhead': 10, 'maxDaysAhead': 30},
      'demoLogins': <Json>[], 'firebase': null,
    },
    'GET /rides': {'rides': <Json>[]},
    'GET /driver/requests': {'online': true, 'requests': <Json>[]},
    'GET /driver/offers': {'offers': <Json>[]},
    'GET /driver/live': {'live': false},
    'GET /ai/messages': {'available': true, 'messages': <Json>[]},
    'GET /locations': {'places': [pwd, comsats, soan]},
  };
}

/// Starts the app. Without a [role], nobody is logged in. [textSize] 2 is the largest in Android's settings.
Future<AppState> startApp(WidgetTester tester, Backend backend, {String? role, Size size = const Size(360, 720), double textSize = 1}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textSize;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues({});
  tester.binding.defaultBinaryMessenger.setMockStreamHandler(
    const EventChannel('com.llfbandit.app_links/events'),
    MockStreamHandler.inline(onListen: (_, _) {}),
  );
  final state = AppState(api: ApiClient(baseUrl: 'http://test:3000', client: backend.client));
  if (role != null) {
    state.api.token = 'token';
    state.user = AppUser.fromJson(user(role));
  }
  await tester.pumpWidget(RepaintBoundary(key: _picture, child: CarpApp(state: state)));
  await tester.pumpAndSettle();
  addTearDown(() => tester.pumpWidget(const SizedBox())); // stops the timers of the pages
  return state;
}

/// Map pictures from the folder CARP_TILES (for the pictures of the app), or none.
class TestTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates tile, TileLayer options) {
    final file = File('${Platform.environment['CARP_TILES']}/${tile.z}-${tile.x}-${tile.y}.png');
    asked.add('${tile.z}/${tile.x}/${tile.y}');
    return file.existsSync() ? FileImage(file) : MemoryImage(TileProvider.transparentImage);
  }

  static final asked = <String>{};
}

final _picture = GlobalKey();

/// Real letters instead of boxes, only for the pictures.
Future<void> loadFonts() async {
  final folder = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<ByteData> file(String name) async => ByteData.sublistView(await File('$folder/$name').readAsBytes());
  await (FontLoader('Roboto')
        ..addFont(file('roboto-regular.ttf'))
        ..addFont(file('roboto-medium.ttf'))
        ..addFont(file('roboto-bold.ttf')))
      .load();
  await (FontLoader('MaterialIcons')..addFont(file('materialicons-regular.otf'))).load();
}

/// Saves the screen as a picture, but only if CARP_PICTURES names a folder.
Future<void> takePicture(WidgetTester tester, String name) async {
  final folder = Platform.environment['CARP_PICTURES'];
  if (folder == null) return;
  await tester.runAsync(() async {
    final screen = _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final picture = await screen.toImage(pixelRatio: 2);
    final bytes = await picture.toByteData(format: ui.ImageByteFormat.png);
    await File('$folder/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
  });
}
