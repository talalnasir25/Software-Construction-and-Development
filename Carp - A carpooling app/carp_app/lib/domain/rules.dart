import 'account.dart';

/// Prices and limits from the backend (business-rules.json). The app only shows
/// them. The backend checks them again for every booking.
class Rules {
  const Rules({
    required this.maxPassengers,
    required this.minMinutesAhead,
    required this.maxDaysAhead,
    this.demoLogins = const [],
  });

  factory Rules.fromJson(Map<String, dynamic> json) {
    final vehicles = json['vehicles'] as Map<String, dynamic>;
    final booking = json['booking'] as Map<String, dynamic>;
    return Rules(
      maxPassengers: {
        for (final type in VehicleType.values)
          type: (vehicles[type.name] as Map<String, dynamic>)['maxPassengers'] as int,
      },
      minMinutesAhead: (booking['minMinutesAhead'] as num).toInt(),
      maxDaysAhead: (booking['maxDaysAhead'] as num).toInt(),
      demoLogins: [
        for (final login in json['demoLogins'] as List<dynamic>? ?? const [])
          DemoLogin.fromJson(login as Map<String, dynamic>),
      ],
    );
  }

  final Map<VehicleType, int> maxPassengers;
  final int minMinutesAhead;
  final int maxDaysAhead;

  /// Ready-made accounts, only there when the demo data is loaded.
  final List<DemoLogin> demoLogins;
}

class DemoLogin {
  const DemoLogin({required this.label, required this.email, required this.password});

  factory DemoLogin.fromJson(Map<String, dynamic> json) => DemoLogin(
        label: json['label'] as String,
        email: json['email'] as String,
        password: json['password'] as String,
      );

  final String label;
  final String email;
  final String password;
}
