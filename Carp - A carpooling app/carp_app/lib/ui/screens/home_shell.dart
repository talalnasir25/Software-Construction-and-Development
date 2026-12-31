import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/account.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../widgets/common.dart';
import 'admin_lists.dart';
import 'admin_overview_screen.dart';
import 'book_ride_screen.dart';
import 'chat_screen.dart';
import 'driver_offers_screen.dart';
import 'driver_requests_screen.dart';
import 'my_rides_screen.dart';
import 'profile_screen.dart';
import 'ride_details_screen.dart';
import 'server_screen.dart';

enum HomeTab { chat, book, requests, offers, overview, rides, users, profile }

/// How a tab looks in the bottom navigation, and its page.
class _Tab {
  const _Tab(this.id, this.label, this.icon, this.selectedIcon, this.page, {String? title}) : title = title ?? label;

  final HomeTab id;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;
  final String title;
}

const _myRides = _Tab(HomeTab.rides, 'My rides', Icons.receipt_long_outlined, Icons.receipt_long, MyRidesScreen());
const _profile = _Tab(HomeTab.profile, 'Profile', Icons.person_outline, Icons.person, ProfileScreen());

/// Every role has its own tabs.
const _tabs = {
  Role.rider: [
    _Tab(HomeTab.chat, 'Chat', Icons.auto_awesome_outlined, Icons.auto_awesome, ChatScreen(), title: 'Book by chat'),
    _Tab(HomeTab.book, 'Book', Icons.local_taxi_outlined, Icons.local_taxi, BookRideScreen(), title: 'Book a ride'),
    _myRides,
    _profile,
  ],
  Role.driver: [
    _Tab(HomeTab.requests, 'Requests', Icons.inbox_outlined, Icons.inbox, DriverRequestsScreen()),
    _Tab(HomeTab.offers, 'Offers', Icons.add_road, Icons.add_road, DriverOffersScreen(), title: 'Offered rides'),
    _myRides,
    _profile,
  ],
  Role.admin: [
    _Tab(HomeTab.overview, 'Overview', Icons.insights_outlined, Icons.insights, AdminOverviewScreen()),
    _Tab(HomeTab.rides, 'Rides', Icons.receipt_long_outlined, Icons.receipt_long, AdminRidesScreen(), title: 'All rides'),
    _Tab(HomeTab.users, 'Users', Icons.people_outline, Icons.people, AdminUsersScreen(), title: 'All users'),
    _profile,
  ],};

/// Main screen after the login.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  /// Changes to another tab, for example from the chat to the booking form.
  static void open(BuildContext context, HomeTab tab) =>
      context.findAncestorStateOfType<_HomeShellState>()?._openTab(tab);

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final _opened = {0}; // a page is built at its first visit and then kept

  late final AppState _app;
  Timer? _sharingTimer;

  @override
  void initState() {
    super.initState();
    _app = AppScope.read(context);
    _app.tapped.addListener(_openTapped);
    // A tap can also have started the app, before this page was there.
    WidgetsBinding.instance.addPostFrameCallback((_) => _openTapped());
    if (_app.user?.role == Role.driver) {
      _checkSharing();
      _app.changes.addListener(_checkSharing);
      _sharingTimer = Timer.periodic(const Duration(seconds: 15), (_) => _checkSharing());
    }
  }

  /// Android only lets an app that is open start sharing the location. Once started, it goes on by itself.
  void _checkSharing() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) unawaited(_app.sharing.check());
  }

  @override
  void dispose() {
    _app.tapped.removeListener(_openTapped);
    _app.changes.removeListener(_checkSharing);
    _sharingTimer?.cancel();
    _app.sharing.stop(); // logged out
    super.dispose();
  }

  /// Opens what a tapped notification is about.
  void _openTapped() {
    final tap = _app.tapped.value;
    if (tap == null || !mounted) return;
    _app.tapped.value = null;
    Navigator.of(context).popUntil((page) => page.isFirst);
    if (tap.rideId case final rideId?) {
      RideDetailsScreen.open(context, rideId);
    } else if (_app.user?.role == Role.driver) {
      _openTab(HomeTab.requests);
    }
  }

  List<_Tab> get _myTabs => _tabs[AppScope.read(context).user!.role]!;

  void _openTab(HomeTab tab) => _open(_myTabs.indexWhere((mine) => mine.id == tab));

  void _open(int index) => setState(() {
        _index = index;
        _opened.add(index);
      });

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final tabs = _myTabs;
    return Scaffold(
      appBar: AppBar(
        title: Text(tabs[_index].title),
        actions: const [ThemeToggleButton(), SizedBox(width: Gap.s)],
      ),
      body: Column(children: [
        ValueListenableBuilder(
          valueListenable: app.isOnline,
          builder: (_, isOnline, _) => isOnline ? const SizedBox() : const _OfflineBar(),
        ),
        Expanded(
          child: IndexedStack(
            index: _index,
            children: [
              // Hidden pages keep their content but stop reloading (see DataBuilder).
              for (final (index, tab) in tabs.indexed)
                TickerMode(enabled: index == _index, child: _opened.contains(index) ? tab.page : const SizedBox()),
            ],
          ),
        ),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _open,
        destinations: [
          for (final tab in tabs)
            NavigationDestination(icon: Icon(tab.icon), selectedIcon: Icon(tab.selectedIcon), label: tab.label),
        ],
      ),
    );
  }
}

/// Shown on every tab while the PC can't be reached. It goes away by itself.
class _OfflineBar extends StatelessWidget {
  const _OfflineBar();

  @override
  Widget build(BuildContext context) {
    final color = context.colors.onErrorContainer;
    return Material(
      color: context.colors.errorContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.m),
        child: Row(children: [
          Icon(Icons.cloud_off_outlined, size: 18, color: color),
          const SizedBox(width: Gap.s),
          Expanded(child: Text("Can't reach the server. Trying again...", style: TextStyle(color: color))),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: color),
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ServerScreen())),
            child: const Text('Address'),
          ),
        ]),
      ),
    );
  }
}
