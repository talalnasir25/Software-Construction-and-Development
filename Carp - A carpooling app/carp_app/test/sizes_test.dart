// Every page on a small phone, a large phone, a phone held sideways and a tablet, each with normal text
// and with the largest text from Android's settings. Anything that does not fit is a problem.

import 'dart:math';

import 'package:carp_app/data/push.dart';
import 'package:carp_app/ui/widgets/ride_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const sizes = {
  'small phone': Size(320, 568),
  'large phone': Size(412, 915),
  'phone held sideways': Size(720, 360),
  'tablet': Size(800, 1280),
};

// Long names, because short ones always fit.
final airport = place(4, 'Islamabad International Airport');
final karachiCompany = place(5, 'G-9 Markaz (Karachi Company)');
const longName = 'Muhammad Abdullah Farooq Siddiqui';
const rating = {'average': 4.8, 'count': 123};
const longVehicle = {'type': 'car', 'model': 'Toyota Corolla Altis Grande', 'color': 'Pearl White', 'plate': 'ISB-1001', 'seats': 4};

Json longRide(String status) => {
      ...ride(status),
      'pickup': karachiCompany, 'dropoff': airport, 'passengers': 4, 'estimatedFare': 12340,
      if (status == 'completed') ...{'finalFare': 12340, 'commission': 1234},
      if (status == 'cancelled') 'cancelReason': 'No driver accepted this ride in time.',
      'rider': {'name': longName, 'phone': '0300-0000001', 'rating': rating},
      'driver': status == 'requested' ? null : {'name': longName, 'phone': '0300-0000051', 'rating': rating, 'vehicle': longVehicle},
    };
final longOffer = {...offer(), 'pickup': karachiCompany, 'dropoff': airport, 'driver': {'name': longName, 'phone': '0300-0000051', 'rating': rating, 'vehicle': longVehicle}};

Json message(int id, String sender, String text, {List<String> choices = const [], List<Json> offers = const [], Json? ride}) =>
    {'id': id, 'sender': sender, 'text': text, 'choices': choices, 'offers': offers, 'ride': ride};

Backend fullBackend() => Backend({
      'GET /config': {
        'vehicles': {'car': {'maxPassengers': 4}, 'bike': {'maxPassengers': 1}},
        'booking': {'minMinutesAhead': 10, 'maxDaysAhead': 30},
        'demoLogins': [for (final label in ['Rider Ayesha', 'Rider Hamza', 'Driver Kashif (car)', 'Driver Naveed (bike)']) {'label': label, 'email': 'demo@example.com', 'password': 'demo'}],
        'firebase': null,
      },
      'GET /ai/messages': {
        'available': true,
        'messages': [
          message(1, 'rider', 'kal subah 8 baje karachi company se airport jana hai, hum 4 log hain aur samaan bhi hai'),
          message(2, 'assistant', 'Your ride is booked.', ride: longRide('accepted')),
          message(3, 'rider', 'I want to go from G-9 to the airport'),
          message(4, 'assistant', 'No driver offers a ride exactly from G-9 Markaz (Karachi Company) to Islamabad International Airport, but 1 nearby ride goes close to it.',
              choices: ["Take $longName's ride", 'Post my own ride', 'Cancel G-9 Markaz (Karachi Company) to Islamabad International Airport, tomorrow (Fri 1 Jan) at 8:00 AM (Rs 110)'],
              offers: [longOffer]),
        ],
      },
      'GET /locations': {'places': [airport, karachiCompany, comsats]},
      'POST /fares/estimate': {'distanceKm': 31.4, 'fares': {'car': 12340, 'bike': 751}},
      'GET /offers': {'offers': [longOffer]},
      'GET /driver/offers': {'offers': [longOffer]},
      'GET /driver/requests': {'online': true, 'requests': [longRide('requested')]},
      'GET /rides': {'rides': [for (final status in ['requested', 'accepted', 'started', 'completed', 'cancelled']) longRide(status)]},
      'GET /admin/summary': {
        'users': {'riders': 12345, 'drivers': 1234, 'driversOnline': 1200},
        'rides': {'total': 123456, 'byChat': 45678, 'requested': 12, 'accepted': 34, 'started': 5, 'completed': 120000, 'cancelled': 3405},
        'money': {'fares': 123456789, 'commission': 12345678},
      },
      'GET /admin/rides': {'total': 123456, 'rides': [for (final status in ['requested', 'completed', 'cancelled']) longRide(status)]},
      'GET /admin/users': {'total': 12345, 'users': [for (final role in ['rider', 'driver']) {...user(role), 'name': longName, 'rideCount': 1234, 'rating': rating}]},
      'POST /auth/forgot': {'ok': true, 'demoCode': '123456'},
    });

void main() {
  setUpAll(loadFonts);
  setUp(() => RideMapView.testTiles = TestTiles.new);

  for (final MapEntry(key: device, value: size) in sizes.entries) {
    for (final textSize in [1.0, 2.0]) {
      final problems = <String>[];
      late WidgetTester tester;
      late Backend backend;

      /// Scrolls through the open page, so that everything on it is drawn once, and writes down what does not fit.
      Future<void> look(String page) async {
        await tester.pumpAndSettle();
        await takePicture(tester, '$device ${textSize.round()}x $page');
        for (final list in tester.stateList<ScrollableState>(find.byType(Scrollable).hitTestable()).toList()) {
          final position = list.position;
          if (position.axis != Axis.vertical || !position.hasContentDimensions) continue;
          while (position.pixels < position.maxScrollExtent) {
            position.jumpTo(min(position.pixels + position.viewportDimension, position.maxScrollExtent));
            await tester.pump();
          }
          position.jumpTo(position.minScrollExtent);
          await tester.pump();
        }
        final problem = tester.takeException();
        if (problem != null) problems.add('$page: ${'$problem'.split('\n').first}');
      }

      Future<void> tap(Finder button) async {
        if (button.evaluate().isEmpty) await tester.scrollUntilVisible(button, 100, scrollable: find.byType(Scrollable).hitTestable().last);
        await tester.ensureVisible(button.first);
        await tester.pumpAndSettle();
        await tester.tap(button.first);
        await tester.pumpAndSettle();
      }

      Future<void> openTab(String name) => tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(name)));
      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }

      void tour(String who, String? role, Future<void> Function(void Function(String status) openRide) steps) {
        testWidgets('$device, text ${textSize.round()}x: $who', (widgetTester) async {
          tester = widgetTester;
          problems.clear();
          backend = fullBackend();
          final app = await startApp(tester, backend, role: role, size: size, textSize: textSize);
          if (role == null) app.connect('http://test:3000').ignore();
          await steps((status) {
            final (latitude, longitude) = (33.60, 73.155);
            backend.answers['GET /rides/9'] = {
              'ride': longRide(status), 'cancelFeeNow': 1234, 'events': [for (final step in ['requested', 'accepted', status]) {'from': null, 'status': step, 'at': tomorrow}],
              'map': rideMap(isLive: status == 'started', driver: status == 'started' ? (latitude, longitude) : null),
            };
            app.tapped.value = const PushTap(rideId: 9);
          });
          expect(problems, isEmpty);
        });
      }

      tour('before the login', null, (_) async {
        await look('log in');
        await tap(find.text('New here? Create an account'));
        await look('sign up as a rider');
        await tap(find.text('I drive'));
        await look('sign up as a driver');
        await back();
        await tap(find.text('Forgot password?'));
        await look('forgot password');
        await tester.enterText(find.byType(TextFormField).last, 'test@example.com');
        await tap(find.text('Send code'));
        await look('forgot password, code');
        await back();
        await tap(find.byTooltip('Server address'));
        await look('server address');
      });

      tour('rider', 'rider', (openRide) async {
        await look('chat');
        await openTab('Book');
        await look('book a ride');
        for (final (field, name) in [('Pickup', 'G-9 Markaz (Karachi Company)'), ('Drop-off', 'Islamabad International Airport')]) {
          await tap(find.text(field));
          await look('search for a place');
          await tap(find.text(name).last);
        }
        await look('book a ride, with offers');
        await openTab('My rides');
        await look('my rides');
        for (final status in ['requested', 'accepted', 'started', 'completed', 'cancelled']) {
          openRide(status);
          await look('ride, $status');
          if (status == 'started') {
            await tap(find.byType(RideMapView));
            await look('full map');
            await back();
          }
          if (status == 'completed') {
            await tap(find.byIcon(Icons.star_outline_rounded));
            await look('rating');
            await back();
          }
          await back();
        }
        await openTab('Profile');
        await look('profile');
        await tap(find.byTooltip('Edit profile'));
        await look('edit profile');
      });

      tour('driver', 'driver', (openRide) async {
        await look('requests');
        await openTab('Offers');
        await look('offers');
        await tap(find.text('Offer a ride'));
        await look('offer a ride');
        await back();
        await openTab('My rides');
        await look('my rides');
        for (final status in ['accepted', 'started', 'completed']) {
          openRide(status);
          await look('ride, $status');
          await back();
        }
        await openTab('Profile');
        await look('profile');
        await tap(find.text('White Suzuki Alto'));
        await look('edit vehicle');
      });

      tour('admin', 'admin', (_) async {
        await look('overview');
        await openTab('Rides');
        await look('all rides');
        await openTab('Users');
        await look('all users');
      });
    }
  }
}
