import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'api_client.dart';

enum SharingState {
  /// No live ride, or not started yet.
  idle,
  sharing,

  /// The driver has not allowed it yet.
  notAllowed,

  /// Android does not ask any more. Only its settings can change that.
  blocked,

  /// The location is switched off for the whole phone.
  gpsOff,
}

/// Sends the driver's position to the backend while a ride is live. The backend decides when
/// that is, and stops it too. It runs as a service with a notification, so it goes on while another
/// app is open, for example one for navigation. Since Android 13, the notification itself only
/// shows if the driver has allowed notifications.
class LocationSharing {
  LocationSharing(this._api);

  final ApiClient _api;
  final state = ValueNotifier(SharingState.idle);

  StreamSubscription<Position>? _positions;
  Future<void> _last = Future.value();
  bool _isSending = false;
  int _stops = 0;

  /// Google's location service also works in buildings. But it refuses if its extra setting
  /// "Location Accuracy" is off, even with GPS on. Then Android's own service takes over.
  bool _googleRefused = false;

  /// Starts or stops the sharing, whatever fits now. Only with [ask] does it bother the driver with a question.
  Future<void> check({bool ask = false}) => _last = _last.then((_) => _check(ask));

  Future<void> _check(bool ask) async {
    final stops = _stops;
    try {
      final isLive = (await _api.get('/driver/live'))['live'] as bool;
      if (stops != _stops) return; // logged out in the meantime
      if (!isLive) return stop();
      if (_positions != null) return;
      final problem = await _problem(ask);
      if (stops != _stops) return;
      if (problem == null) {
        _start();
      } else {
        state.value = problem;
      }
    } on ApiException {
      // Without a connection everything stays as it is. The next check comes soon.
    } on Exception catch (error) {
      debugPrint('Sharing the location failed: $error');
    }
  }

  Future<SharingState?> _problem(bool ask) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      _googleRefused = false; // it was right
      if (ask) await Geolocator.openLocationSettings();
      return SharingState.gpsOff;
    }
    if (ask && state.value == SharingState.blocked) await Geolocator.openAppSettings();
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && ask) permission = await Geolocator.requestPermission();
    return switch (permission) {
      LocationPermission.whileInUse || LocationPermission.always => null,
      LocationPermission.deniedForever => SharingState.blocked,
      // Android only says "blocked" as the answer to a question, so remember it.
      _ => state.value == SharingState.blocked ? SharingState.blocked : SharingState.notAllowed,
    };
  }

  void _start() {
    _positions = Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.high,
        forceLocationManager: _googleRefused,
        intervalDuration: const Duration(seconds: 5),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Carp shares your location',
          notificationText: 'Your rider can see where you are until the ride ends.',
          notificationChannelName: 'Location during a ride',
          notificationIcon: AndroidResource(name: 'ic_notification'),
          enableWakeLock: true,
          setOngoing: true,
        ),
      ),
    ).listen(_send, onError: (Object error) {
      debugPrint('The location stopped: $error');
      stop(); // the next check finds out why
      if (error is LocationServiceDisabledException && !_googleRefused) {
        _googleRefused = true;
        check();
      }
    });
    state.value = SharingState.sharing;
  }

  Future<void> _send(Position position) async {
    if (_isSending) return; // a slow connection: skip this one, the next is newer
    _isSending = true;
    final stops = _stops;
    try {
      final answer = await _api.put('/driver/position', body: {'latitude': position.latitude, 'longitude': position.longitude});
      if (answer['live'] == false && stops == _stops) stop();
    } on ApiException {
      // The next position comes in a few seconds.
    } finally {
      _isSending = false;
    }
  }

  void stop() {
    _stops++;
    unawaited(_positions?.cancel());
    _positions = null;
    state.value = SharingState.idle;
  }
}
