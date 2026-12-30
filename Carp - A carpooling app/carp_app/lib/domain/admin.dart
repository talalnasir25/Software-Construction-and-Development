// What the admin sees. Plain data, filled from the backend's JSON.

import 'account.dart';
import 'ride.dart';

/// The numbers on the overview page.
class AdminSummary {
  const AdminSummary({
    required this.riders,
    required this.drivers,
    required this.driversOnline,
    required this.rides,
    required this.ridesByChat,
    required this.ridesByStatus,
    required this.fares,
    required this.commission,
  });

  factory AdminSummary.fromJson(Map<String, dynamic> json) {
    final users = json['users'] as Map<String, dynamic>;
    final rides = json['rides'] as Map<String, dynamic>;
    final money = json['money'] as Map<String, dynamic>;
    return AdminSummary(
      riders: users['riders'] as int,
      drivers: users['drivers'] as int,
      driversOnline: users['driversOnline'] as int,
      rides: rides['total'] as int,
      ridesByChat: rides['byChat'] as int,
      ridesByStatus: {for (final status in RideStatus.values) status: rides[status.name] as int},
      fares: money['fares'] as int,
      commission: money['commission'] as int,
    );
  }

  final int riders;
  final int drivers;
  final int driversOnline;
  final int rides;
  final int ridesByChat;
  final Map<RideStatus, int> ridesByStatus;

  /// Of all completed rides, in rupees.
  final int fares;
  final int commission;
}

/// An account in the admin's list.
class Member {
  const Member({required this.user, required this.rideCount});

  factory Member.fromJson(Map<String, dynamic> json) =>
      Member(user: AppUser.fromJson(json), rideCount: json['rideCount'] as int);

  final AppUser user;
  final int rideCount;
}

/// The newest entries of a list that can be longer.
typedef Newest<T> = ({int total, List<T> items});
