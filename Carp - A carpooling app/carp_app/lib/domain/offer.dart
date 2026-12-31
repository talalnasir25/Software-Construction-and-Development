import 'account.dart';
import 'ride.dart';

/// A ride that a driver offers. A rider nearby can take it.
class Offer {
  const Offer({
    required this.id,
    required this.pickup,
    required this.dropoff,
    required this.pickupAt,
    required this.vehicleType,
    required this.seats,
    required this.distanceKm,
    required this.fare,
    required this.isFree,
    required this.driver,
    this.pickupKm,
    this.dropoffKm,
  });

  factory Offer.fromJson(Map<String, dynamic> json) => Offer(
        id: json['id'] as int,
        pickup: Place.fromJson(json['pickup'] as Map<String, dynamic>),
        dropoff: Place.fromJson(json['dropoff'] as Map<String, dynamic>),
        pickupAt: DateTime.parse(json['pickupAt'] as String),
        vehicleType: VehicleType.values.byName(json['vehicleType'] as String),
        seats: json['seats'] as int,
        distanceKm: (json['distanceKm'] as num).toDouble(),
        fare: json['fare'] as int,
        isFree: json['isFree'] as bool,
        driver: Contact.fromJson(json['driver'] as Map<String, dynamic>),
        pickupKm: (json['pickupKm'] as num?)?.toDouble(),
        dropoffKm: (json['dropoffKm'] as num?)?.toDouble(),
      );

  final int id;
  final Place pickup;
  final Place dropoff;
  final DateTime pickupAt;
  final VehicleType vehicleType;
  final int seats;
  final double distanceKm;
  final int fare;

  /// False after somebody took it, or after the driver removed it.
  final bool isFree;

  /// With the phone number, so the rider can call first.
  final Contact driver;

  /// How far it starts and ends from the places that the rider wants. Only there after a search.
  final double? pickupKm;
  final double? dropoffKm;
}
