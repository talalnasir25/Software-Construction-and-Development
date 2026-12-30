import 'package:flutter/material.dart';

import '../../domain/account.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../widgets/common.dart';
import 'book_ride_screen.dart';
import 'driver_requests_screen.dart';
import 'my_rides_screen.dart';
import 'profile_screen.dart';

/// One tab in the bottom navigation.
class _Tab {
  const _Tab(this.label, this.icon, this.selectedIcon, this.page);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;
}

const _myRides = _Tab('My rides', Icons.receipt_long_outlined, Icons.receipt_long, MyRidesScreen());
const _profile = _Tab('Profile', Icons.person_outline, Icons.person, ProfileScreen());

/// Every role has its own tabs.
const _tabs = {
  Role.rider: [
    _Tab('Book a ride', Icons.local_taxi_outlined, Icons.local_taxi, BookRideScreen()),
    _myRides,
    _profile,
  ],
  Role.driver: [
    _Tab('Requests', Icons.inbox_outlined, Icons.inbox, DriverRequestsScreen()),
    _myRides,
    _profile,
  ],
  Role.admin: [_profile],
};

/// Main screen after the login.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final _opened = {0}; // a page is built at its first visit and then kept

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs[AppScope.of(context).user!.role]!;
    return Scaffold(
      appBar: AppBar(
        title: Text(tabs[_index].label),
        actions: const [ThemeToggleButton(), SizedBox(width: Gap.s)],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          // Hidden pages keep their content but stop reloading (see DataBuilder).
          for (final (index, tab) in tabs.indexed)
            TickerMode(enabled: index == _index, child: _opened.contains(index) ? tab.page : const SizedBox()),
        ],
      ),
      bottomNavigationBar: tabs.length < 2
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (index) => setState(() {
                _index = index;
                _opened.add(index);
              }),
              destinations: [
                for (final tab in tabs)
                  NavigationDestination(icon: Icon(tab.icon), selectedIcon: Icon(tab.selectedIcon), label: tab.label),
              ],
            ),
    );
  }
}
