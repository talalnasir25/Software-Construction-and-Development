// Places and rides. Plain data, filled from the backend's JSON.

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

  bool get isActive => this == requested || this == accepted || this == started;
}

/// The other person of a ride: the driver for a rider, the rider for a driver.
class Contact {
  const Contact({required this.name, this.phone, this.vehicle});

  factory Contact.fromJson(Map<String, dynamic> json) {
    final vehicle = json['vehicle'] as Map<String, dynamic>?;
    return Contact(
      name: json['name'] as String,
      phone: json['phone'] as String?,
      vehicle: vehicle == null ? null : '${vehicle['color']} ${vehicle['model']} · ${vehicle['plate']}',
    );
  }

  final String name;

  /// Only there while the ride is accepted or started.
  final String? phone;
  final String? vehicle;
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

  int get fare => finalFare ?? estimatedFare;
}

/// One line in a ride's history.
class RideEvent {
  const RideEvent(this.status, this.at);

  factory RideEvent.fromJson(Map<String, dynamic> json) =>
      RideEvent(RideStatus.values.byName(json['status'] as String), DateTime.parse(json['at'] as String));

  final RideStatus status;
  final DateTime at;
}

class RideDetails {
  const RideDetails({required this.ride, required this.events, required this.cancelFeeNow});

  factory RideDetails.fromJson(Map<String, dynamic> json) => RideDetails(
        ride: Ride.fromJson(json['ride'] as Map<String, dynamic>),
        events: [for (final event in json['events'] as List<dynamic>) RideEvent.fromJson(event as Map<String, dynamic>)],
        cancelFeeNow: json['cancelFeeNow'] as int,
      );

  final Ride ride;
  final List<RideEvent> events;

  /// What cancelling would cost the rider right now, in rupees.
  final int cancelFeeNow;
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
