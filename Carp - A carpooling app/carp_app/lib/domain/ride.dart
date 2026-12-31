// Places and rides. Plain data, filled from the backend's JSON.

import 'package:latlong2/latlong.dart';

import 'account.dart';

class Place {
  const Place({required this.id, required this.name, required this.area, required this.city});

  factory Place.fromJson(Map<String, dynamic> json) => Place(
        id: json['id'] as int,
        name: json['name'] as String,
        area: json['area'] as String,
        city: json['city'] as String,
      );

  final int id;
  final String name;
  final String area;
  final String city;
}

enum RideStatus {
  requested('Waiting for a driver'),
  accepted('Accepted'),
  started('On the way'),
  completed('Completed'),
  cancelled('Cancelled');

  const RideStatus(this.label);
  final String label;
}

/// The other person of a ride: the driver for a rider, the rider for a driver.
class Contact {
  const Contact({required this.name, this.phone, this.rating, this.vehicle});

  factory Contact.fromJson(Map<String, dynamic> json) {
    final vehicle = json['vehicle'] as Map<String, dynamic>?;
    return Contact(
      name: json['name'] as String,
      phone: json['phone'] as String?,
      rating: Rating.fromJson(json['rating'] as Map<String, dynamic>?),
      vehicle: vehicle == null ? null : '${vehicle['color']} ${vehicle['model']} · ${vehicle['plate']}',
    );
  }

  final String name;

  /// Only there while the ride is accepted or started.
  final String? phone;
  final Rating? rating;
  final String? vehicle;
}

/// What one person gave for one ride.
class GivenRating {
  const GivenRating(this.stars, {this.comment});

  static GivenRating? fromJson(Map<String, dynamic>? json) =>
      json == null ? null : GivenRating(json['stars'] as int, comment: json['comment'] as String?);

  final int stars;

  /// Only for the person who wrote it, and for the admin.
  final String? comment;
}

class Ride {
  const Ride({
    required this.id,
    required this.status,
    required this.pickup,
    required this.dropoff,
    required this.pickupAt,
    required this.passengers,
    required this.vehicleType,
    required this.distanceKm,
    required this.estimatedFare,
    required this.bookedByAi,
    required this.rider,
    this.driver,
    this.finalFare,
    this.commission,
    this.cancelFee = 0,
    this.cancelReason,
    this.byRider,
    this.byDriver,
  });

  factory Ride.fromJson(Map<String, dynamic> json) => Ride(
        id: json['id'] as int,
        status: RideStatus.values.byName(json['status'] as String),
        pickup: Place.fromJson(json['pickup'] as Map<String, dynamic>),
        dropoff: Place.fromJson(json['dropoff'] as Map<String, dynamic>),
        pickupAt: DateTime.parse(json['pickupAt'] as String),
        passengers: json['passengers'] as int,
        vehicleType: VehicleType.values.byName(json['vehicleType'] as String),
        distanceKm: (json['distanceKm'] as num).toDouble(),
        estimatedFare: json['estimatedFare'] as int,
        finalFare: json['finalFare'] as int?,
        commission: json['commission'] as int?,
        cancelFee: json['cancelFee'] as int,
        cancelReason: json['cancelReason'] as String?,
        bookedByAi: json['bookedBy'] == 'ai',
        rider: Contact.fromJson(json['rider'] as Map<String, dynamic>),
        driver: json['driver'] == null ? null : Contact.fromJson(json['driver'] as Map<String, dynamic>),
        byRider: GivenRating.fromJson((json['ratings'] as Map<String, dynamic>)['byRider'] as Map<String, dynamic>?),
        byDriver: GivenRating.fromJson((json['ratings'] as Map<String, dynamic>)['byDriver'] as Map<String, dynamic>?),
      );

  final int id;
  final RideStatus status;
  final Place pickup;
  final Place dropoff;
  final DateTime pickupAt;
  final int passengers;
  final VehicleType vehicleType;
  final double distanceKm;
  final int estimatedFare;
  final int? finalFare;

  /// Carp's part of the fare. Only drivers and the admin get it.
  final int? commission;
  final int cancelFee;
  final String? cancelReason;
  final bool bookedByAi;
  final Contact rider;
  final Contact? driver;

  /// The stars for the driver, and the stars for the rider. Everyone only gets their own, the admin gets both.
  final GivenRating? byRider;
  final GivenRating? byDriver;

  int get fare => finalFare ?? estimatedFare;

  GivenRating? ratingBy(Role role) => role == Role.driver ? byDriver : byRider;
}

/// One line in a ride's history.
class RideEvent {
  const RideEvent(this.status, this.at, {this.driverLeft = false});

  factory RideEvent.fromJson(Map<String, dynamic> json) => RideEvent(
        RideStatus.values.byName(json['status'] as String),
        DateTime.parse(json['at'] as String),
        driverLeft: json['status'] == 'requested' && json['from'] == 'accepted',
      );

  final RideStatus status;
  final DateTime at;

  /// The driver cancelled in time, so the ride waits for another driver.
  final bool driverLeft;
}

/// Where everything is. The driver is only there while the ride is live: shortly before the pickup, and until the end.
class RideMap {
  const RideMap({
    required this.pickup,
    required this.dropoff,
    required this.isLive,
    required this.minutesBeforePickup,
    this.driver,
    this.secondsAgo = 0,
  });

  factory RideMap.fromJson(Map<String, dynamic> json) {
    LatLng point(Map<String, dynamic> json) =>
        LatLng((json['latitude'] as num).toDouble(), (json['longitude'] as num).toDouble());
    final driver = json['driver'] as Map<String, dynamic>?;
    return RideMap(
      pickup: point(json['pickup'] as Map<String, dynamic>),
      dropoff: point(json['dropoff'] as Map<String, dynamic>),
      isLive: json['isLive'] as bool,
      minutesBeforePickup: json['minutesBeforePickup'] as int,
      driver: driver == null ? null : point(driver),
      secondsAgo: driver?['secondsAgo'] as int? ?? 0,
    );
  }

  final LatLng pickup;
  final LatLng dropoff;
  final bool isLive;
  final int minutesBeforePickup;
  final LatLng? driver;

  /// How old the driver's position is.
  final int secondsAgo;
}

class RideDetails {
  const RideDetails({required this.ride, required this.events, required this.cancelFeeNow, this.map});

  factory RideDetails.fromJson(Map<String, dynamic> json) => RideDetails(
        ride: Ride.fromJson(json['ride'] as Map<String, dynamic>),
        events: [for (final event in json['events'] as List<dynamic>) RideEvent.fromJson(event as Map<String, dynamic>)],
        cancelFeeNow: json['cancelFeeNow'] as int,
        map: json['map'] == null ? null : RideMap.fromJson(json['map'] as Map<String, dynamic>),
      );

  final Ride ride;
  final List<RideEvent> events;

  /// What cancelling would cost the rider right now, in rupees.
  final int cancelFeeNow;

  /// Missing if the backend on the PC is older than the app.
  final RideMap? map;
}

class FareEstimate {
  const FareEstimate({required this.distanceKm, required this.fares});

  factory FareEstimate.fromJson(Map<String, dynamic> json) => FareEstimate(
        distanceKm: (json['distanceKm'] as num).toDouble(),
        fares: {
          for (final type in VehicleType.values) type: (json['fares'] as Map<String, dynamic>)[type.name] as int,
        },
      );

  final double distanceKm;
  final Map<VehicleType, int> fares;
}
