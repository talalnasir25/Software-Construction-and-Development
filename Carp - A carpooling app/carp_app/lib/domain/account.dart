// People and their vehicles. Plain data, filled from the backend's JSON.

enum Role { rider, driver, admin }

enum VehicleType {
  car('Car'),
  bike('Bike');

  const VehicleType(this.label);
  final String label;
}

/// The stars that someone got from the people they rode with.
class Rating {
  const Rating(this.average, this.count);

  /// Null for someone who has no rating yet.
  static Rating? fromJson(Map<String, dynamic>? json) =>
      json == null ? null : Rating((json['average'] as num).toDouble(), json['count'] as int);

  final double average;
  final int count;

  Map<String, dynamic> toJson() => {'average': average, 'count': count};

  /// "★ 4.8 (23)"
  @override
  String toString() => '★ ${average.toStringAsFixed(1)} ($count)';
}

class Vehicle {
  const Vehicle({
    required this.type,
    required this.model,
    required this.color,
    required this.plate,
    required this.seats,
  });

  factory Vehicle.fromJson(Map<String, dynamic> json) => Vehicle(
        type: VehicleType.values.byName(json['type'] as String),
        model: json['model'] as String,
        color: json['color'] as String,
        plate: json['plate'] as String,
        seats: json['seats'] as int,
      );

  final VehicleType type;
  final String model;
  final String color;
  final String plate;

  /// Passengers it can take, without the driver.
  final int seats;

  Map<String, dynamic> toJson() => {'type': type.name, 'model': model, 'color': color, 'plate': plate, 'seats': seats};
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    this.rating,
    this.isOnline = false,
    this.vehicle,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as int,
        name: json['name'] as String,
        email: json['email'] as String,
        phone: json['phone'] as String,
        role: Role.values.byName(json['role'] as String),
        rating: Rating.fromJson(json['rating'] as Map<String, dynamic>?),
        isOnline: json['isOnline'] as bool? ?? false,
        vehicle: json['vehicle'] == null ? null : Vehicle.fromJson(json['vehicle'] as Map<String, dynamic>),
      );

  final int id;
  final String name;
  final String email;
  final String phone;
  final Role role;
  final Rating? rating;

  /// Only for drivers: do they want to receive ride requests right now?
  final bool isOnline;
  final Vehicle? vehicle;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'role': role.name,
        'rating': rating?.toJson(),
        'isOnline': isOnline,
        'vehicle': vehicle?.toJson(),
      };
}

/// "Sara Malik" becomes "SM".
String initialsOf(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toList();
  if (words.isEmpty) return '?';
  final letters = words.length == 1 ? words.first[0] : words.first[0] + words.last[0];
  return letters.toUpperCase();
}
