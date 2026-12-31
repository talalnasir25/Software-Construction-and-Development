import 'dart:math';

import '../domain/account.dart';
import '../domain/admin.dart';
import '../domain/chat.dart';
import '../domain/offer.dart';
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

  /// If a driver cancels in time, the ride goes back to "requested" for the other drivers.
  Future<Ride> cancelRide(int id) async => _ride(await post('/rides/$id/cancel'));

  Future<Ride> rateRide(int id, {required int stars, String comment = ''}) async =>
      _ride(await put('/rides/$id/rating', body: {'stars': stars, 'comment': comment}));

  /// Rides that drivers offer near this route, the next ones first.
  Future<List<Offer>> offersNear(Place pickup, Place dropoff) async =>
      _offers(await get('/offers', query: {'pickupId': '${pickup.id}', 'dropoffId': '${dropoff.id}'}));

  Future<Ride> takeOffer(int id, {required int passengers, required String requestKey}) async =>
      _ride(await post('/offers/$id/take', body: {'passengers': passengers, 'requestKey': requestKey}));

  // The chat with the booking agent
  Future<Chat> chat() async {
    final answer = await get('/ai/messages');
    return Chat(isAvailable: answer['available'] as bool, messages: _messages(answer));
  }

  /// Sends a message and returns it together with the answer. The AI may need a while.
  Future<List<ChatMessage>> sendChat(String text, String requestKey) async => _messages(await post(
        '/ai/messages',
        body: {'text': text, 'requestKey': requestKey},
        timeout: const Duration(seconds: 60),
      ));

  /// Starts an empty chat. The booked rides stay.
  Future<void> newChat() => delete('/ai/messages');

  // For drivers
  Future<List<Ride>> openRequests() async => _rides(await get('/driver/requests'), 'requests');

  Future<Ride> acceptRide(int id) async => _ride(await post('/rides/$id/accept'));

  Future<Ride> startRide(int id) async => _ride(await post('/rides/$id/start'));

  Future<Ride> completeRide(int id) async => _ride(await post('/rides/$id/complete'));

  Future<List<Offer>> myOffers() async => _offers(await get('/driver/offers'));

  Future<void> offerRide({required Place pickup, required Place dropoff, required DateTime pickupAt}) => post(
        '/driver/offers',
        body: {'pickupId': pickup.id, 'dropoffId': dropoff.id, 'pickupAt': pickupAt.toUtc().toIso8601String()},
      );

  Future<void> removeOffer(int id) => delete('/driver/offers/$id');

  // For the admin
  Future<AdminSummary> adminSummary() async => AdminSummary.fromJson(await get('/admin/summary'));

  Future<Newest<Ride>> allRides({RideStatus? status, required int limit}) async {
    final answer = await get('/admin/rides', query: {'status': ?status?.name, 'limit': '$limit'});
    return (total: answer['total'] as int, items: _rides(answer, 'rides'));
  }

  Future<Newest<Member>> allUsers({Role? role, required int limit}) async {
    final answer = await get('/admin/users', query: {'role': ?role?.name, 'limit': '$limit'});
    final users = [for (final user in answer['users'] as List<dynamic>) Member.fromJson(user as Map<String, dynamic>)];
    return (total: answer['total'] as int, items: users);
  }
}

Ride _ride(Map<String, dynamic> answer) => Ride.fromJson(answer['ride'] as Map<String, dynamic>);

List<Ride> _rides(Map<String, dynamic> answer, String name) =>
    [for (final ride in answer[name] as List<dynamic>) Ride.fromJson(ride as Map<String, dynamic>)];

List<Offer> _offers(Map<String, dynamic> answer) =>
    [for (final offer in answer['offers'] as List<dynamic>) Offer.fromJson(offer as Map<String, dynamic>)];

List<ChatMessage> _messages(Map<String, dynamic> answer) =>
    [for (final message in answer['messages'] as List<dynamic>) ChatMessage.fromJson(message as Map<String, dynamic>)];

/// Goes along with every booking and chat message. If the connection drops and
/// the same thing is sent again with the same key, there is still only one ride.
String newRequestKey() {
  final random = Random.secure();
  return [for (var i = 0; i < 16; i++) random.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
}
