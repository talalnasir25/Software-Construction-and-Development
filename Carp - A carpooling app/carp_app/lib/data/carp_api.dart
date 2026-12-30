import '../domain/account.dart';
import '../domain/ride.dart';
import 'api_client.dart';

/// Every request about places and rides, with ready-made classes instead of raw JSON.
extension CarpApi on ApiClient {
  /// All places, or the best matches for a search text. Typos are fine.
  Future<List<Place>> places([String search = '']) async {
    final answer = await get('/locations', query: search.trim().isEmpty ? null : {'search': search.trim()});
    return [for (final place in answer['places'] as List<dynamic>) Place.fromJson(place as Map<String, dynamic>)];
  }

  Future<FareEstimate> estimateFare(Place pickup, Place dropoff) async =>
      FareEstimate.fromJson(await post('/fares/estimate', body: {'pickupId': pickup.id, 'dropoffId': dropoff.id}));

  /// [requestKey] makes sure that sending the same booking twice still makes one ride.
  Future<Ride> bookRide({
    required Place pickup,
    required Place dropoff,
    required DateTime pickupAt,
    required int passengers,
    required VehicleType vehicleType,
    required String requestKey,
  }) async =>
      _ride(await post('/rides', body: {
        'pickupId': pickup.id,
        'dropoffId': dropoff.id,
        'pickupAt': pickupAt.toUtc().toIso8601String(),
        'passengers': passengers,
        'vehicleType': vehicleType.name,
        'requestKey': requestKey,
      }));

  Future<List<Ride>> upcomingRides() async => _rides(await get('/rides', query: {'list': 'upcoming'}), 'rides');

  Future<List<Ride>> pastRides() async => _rides(await get('/rides', query: {'list': 'past'}), 'rides');

  Future<RideDetails> rideDetails(int id) async => RideDetails.fromJson(await get('/rides/$id'));

  Future<Ride> cancelRide(int id) async => _ride(await post('/rides/$id/cancel'));

  // For drivers
  Future<List<Ride>> openRequests() async => _rides(await get('/driver/requests'), 'requests');

  Future<Ride> acceptRide(int id) async => _ride(await post('/rides/$id/accept'));

  Future<Ride> startRide(int id) async => _ride(await post('/rides/$id/start'));

  Future<Ride> completeRide(int id) async => _ride(await post('/rides/$id/complete'));
}

Ride _ride(Map<String, dynamic> answer) => Ride.fromJson(answer['ride'] as Map<String, dynamic>);

List<Ride> _rides(Map<String, dynamic> answer, String name) =>
    [for (final ride in answer[name] as List<dynamic>) Ride.fromJson(ride as Map<String, dynamic>)];
