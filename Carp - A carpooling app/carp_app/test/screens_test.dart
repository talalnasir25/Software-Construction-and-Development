// The new screens on a small phone. Text that does not fit makes a test fail by itself.

import 'dart:async';

import 'package:carp_app/data/api_client.dart';
import 'package:carp_app/data/push.dart';
import 'package:carp_app/data/session_store.dart';
import 'package:carp_app/domain/account.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

Json message(int id, String sender, String text, {List<String> choices = const [], List<Json> offers = const [], Json? ride}) =>
    {'id': id, 'sender': sender, 'text': text, 'choices': choices, 'offers': offers, 'ride': ride};

/// The button behind an open question keeps spinning, so the screen never "settles".
Future<void> openDialog(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A phone where Android's safe storage does not work.
class BrokenStorage implements FlutterSecureStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw PlatformException(code: 'KeyStoreException');
}

void main() {
  setUpAll(loadFonts);

  testWidgets('chat: a ride nearby has the phone number, and a tap takes it', (tester) async {
    const take = "Take Kashif Gill's ride: Soan Garden to COMSATS University, tomorrow at 8:00 AM";
    final saved = <Json>[];
    final backend = Backend({
      'GET /ai/messages': (Json _) => {'available': true, 'messages': saved},
      'POST /ai/messages': (Json body) {
        final newest = body['text'] == take
            ? [message(3, 'rider', take), message(4, 'assistant', 'Your ride is booked.', ride: ride('accepted'))]
            : [
                message(1, 'rider', body['text'] as String),
                message(2, 'assistant', 'No driver offers a ride exactly from PWD Housing Society to COMSATS University, but 1 nearby ride goes close to it.',
                    choices: [take, 'Post my own ride'], offers: [offer()]),
              ];
        saved.addAll(newest);
        return {'messages': newest};
      },
    });
    await startApp(tester, backend, role: 'rider');
    await takePicture(tester, 'chat-empty');
    await tester.tap(find.text('I want to go from PWD to COMSATS'));
    await tester.pumpAndSettle();
    expect(find.text('0300-0000051'), findsOneWidget);
    expect(find.text('Pickup 1.3 km away, drop-off exactly there'), findsOneWidget);
    expect(find.text(take), findsNothing, reason: 'the button on the card is enough');
    expect(find.text('Post my own ride'), findsOneWidget);
    await takePicture(tester, 'chat-offers');

    await tester.ensureVisible(find.text('Take this ride'));
    await tester.tap(find.text('Take this ride'));
    await tester.pumpAndSettle();
    expect(backend.bodiesOf('POST /ai/messages').last['text'], take);
    expect(find.text('Your ride is booked.'), findsOneWidget);
    expect(find.text('Accepted'), findsOneWidget);
  });

  testWidgets('chat: a long answer is shown from its start, a short one at the bottom', (tester) async {
    var id = 0;
    final backend = Backend({
      'POST /ai/messages': (Json body) => {
            'messages': [
              message(++id, 'rider', body['text'] as String),
              if (body['text'] == 'thanks')
                message(++id, 'assistant', "You're welcome!")
              else
                message(++id, 'assistant', '4 nearby rides go close to it.',
                    choices: ['1', '2', '3', '4', 'Post my own ride'], offers: [for (var i = 0; i < 4; i++) offer()]),
            ],
          },
    });
    await startApp(tester, backend, role: 'rider');
    await tester.tap(find.text('I want to go from PWD to COMSATS'));
    await tester.pumpAndSettle();
    final list = tester.getRect(find.byType(ListView));
    expect(tester.getTopLeft(find.text('4 nearby rides go close to it.')).dy, inInclusiveRange(list.top, list.top + 40));
    await takePicture(tester, 'chat-long-answer');

    await tester.enterText(find.byType(TextField), 'thanks');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(find.text("You're welcome!")).dy, inInclusiveRange(list.bottom - 60, list.bottom));
  });

  testWidgets('chat: an offer that is gone has no button and no phone number', (tester) async {
    final messages = [message(1, 'rider', 'PWD to COMSATS'), message(2, 'assistant', 'One ride nearby.', choices: ['Take', 'Cancel PWD Housing Society to Islamabad International Airport, tomorrow (Fri 1 Jan) at 8:00 AM (Rs 110)'], offers: [offer(isFree: false)])];
    await startApp(tester, Backend({'GET /ai/messages': {'available': true, 'messages': messages}}), role: 'rider');
    await takePicture(tester, 'long-button');
    expect(find.text('Not available any more'), findsOneWidget);
    expect(find.text('Take this ride'), findsNothing);
    expect(find.textContaining('0300'), findsNothing);
  });

  testWidgets('booking form: shows rides nearby and takes one', (tester) async {
    final backend = Backend({
      'POST /fares/estimate': {'distanceKm': 20.2, 'fares': {'car': 1160, 'bike': 505}},
      'GET /offers': {'offers': [offer()]},
      'POST /offers/7/take': {'ride': ride('accepted')},
      'GET /rides/9': {'ride': ride('accepted'), 'events': [{'from': null, 'status': 'requested', 'at': tomorrow}], 'cancelFeeNow': 0},
    });
    await startApp(tester, backend, role: 'rider');
    await tester.tap(find.text('Book'));
    await tester.pumpAndSettle();
    for (final (field, name) in [('Pickup', 'PWD Housing Society'), ('Drop-off', 'COMSATS University')]) {
      await tester.tap(find.text(field));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }
    expect(find.text('Estimated fare: Rs 1,160'), findsOneWidget);
    await tester.dragUntilVisible(find.text('Take this ride'), find.byType(ListView).last, const Offset(0, -100));
    await tester.ensureVisible(find.text('Take this ride'));
    await tester.pumpAndSettle();
    await takePicture(tester, 'form-offers');
    await tester.tap(find.text('Take this ride'));
    await openDialog(tester);
    await tester.tap(find.text('Take ride'));
    await tester.pumpAndSettle();
    expect(backend.bodiesOf('POST /offers/7/take').single['passengers'], 1);
    expect(find.text('Ride details'), findsOneWidget);
    await takePicture(tester, 'ride-details');
  });

  testWidgets('driver: offers a ride and removes it', (tester) async {
    final offers = <Json>[];
    final backend = Backend({
      'GET /driver/offers': (Json _) => {'offers': offers},
      'POST /driver/offers': (Json _) {
        offers.add(offer());
        return {'offer': offers.single};
      },
      'DELETE /driver/offers/7': (Json _) {
        offers.clear();
        return {'ok': true};
      },
    });
    await startApp(tester, backend, role: 'driver');
    await tester.tap(find.text('Offers'));
    await tester.pumpAndSettle();
    expect(find.text('You offer no rides'), findsOneWidget);
    await tester.tap(find.text('Offer a ride'));
    await tester.pumpAndSettle();
    await takePicture(tester, 'offer-form');
    await tester.tap(find.text('Offer this ride'));
    await tester.pumpAndSettle();
    expect(find.text('Please choose a pickup and a drop-off place.'), findsOneWidget);
    for (final (field, name) in [('Pickup', 'Soan Garden'), ('Drop-off', 'COMSATS University')]) {
      await tester.tap(find.text(field));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Choose a time'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Offer this ride'));
    await tester.pumpAndSettle();
    expect(backend.bodiesOf('POST /driver/offers').single, containsPair('pickupId', 3));
    expect(find.text('Remove'), findsOneWidget);
    await takePicture(tester, 'driver-offers');
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('You offer no rides'), findsOneWidget);
  });

  testWidgets('forgot password: email, code, new password, logged in', (tester) async {
    final backend = Backend({
      'POST /auth/forgot': {'ok': true, 'demoCode': '123456'},
      'POST /auth/reset': (Json body) => body['code'] == '123456'
          ? {'token': 'new', 'user': user('rider')}
          : {'error': {'code': 'WRONG_CODE', 'message': 'This code is wrong or too old.'}},
    });
    await startApp(tester, backend);
    await tester.ensureVisible(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await takePicture(tester, 'login');
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'test@example.com');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(find.textContaining('123456'), findsOneWidget);
    Future<void> save(String code) async {
      await tester.enterText(find.widgetWithText(TextFormField, '6-digit code'), code);
      await tester.enterText(find.widgetWithText(TextFormField, 'New password'), 'new-password');
      await tester.tap(find.text('Save and log in'));
      await tester.pumpAndSettle();
    }

    await save('999999');
    expect(find.text('This code is wrong or too old.'), findsOneWidget);
    await takePicture(tester, 'forgot-code');
    await save('123456');
    expect(find.text('Book by chat'), findsOneWidget);
    expect(backend.bodiesOf('POST /auth/reset').last, {'email': 'test@example.com', 'code': '123456', 'password': 'new-password'});
  });

  testWidgets('rating: stars for a completed ride', (tester) async {
    var ratings = <String, dynamic>{'byRider': null, 'byDriver': null};
    final backend = Backend({
      'GET /rides/9': (Json _) =>
          {'ride': ride('completed', ratings: ratings), 'events': [{'from': null, 'status': 'requested', 'at': tomorrow}], 'cancelFeeNow': 0},
      'PUT /rides/9/rating': (Json body) {
        ratings = {'byRider': {'stars': body['stars'], 'comment': body['comment']}, 'byDriver': null};
        return {'ride': ride('completed', ratings: ratings)};
      },
    });
    final app = await startApp(tester, backend, role: 'rider');
    app.tapped.value = const PushTap(rideId: 9); // a tap on "You have arrived"
    await tester.pumpAndSettle();
    expect(find.text('Ride details'), findsOneWidget);
    await takePicture(tester, 'rating-card');
    await tester.tap(find.byIcon(Icons.star_outline_rounded).at(3));
    await tester.pumpAndSettle();
    await takePicture(tester, 'rating-dialog');
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(backend.bodiesOf('PUT /rides/9/rating').single['stars'], 4);
  });

  testWidgets('driver: cancels an accepted ride, which goes back to the others', (tester) async {
    final backend = Backend({
      'GET /rides/9': {'ride': ride('accepted'), 'events': [{'from': null, 'status': 'requested', 'at': tomorrow}], 'cancelFeeNow': 0},
      'POST /rides/9/cancel': {'ride': ride('requested')},
    });
    final app = await startApp(tester, backend, role: 'driver');
    app.tapped.value = const PushTap(rideId: 9);
    await tester.pumpAndSettle();
    await takePicture(tester, 'driver-ride');
    await tester.tap(find.text('Cancel'));
    await openDialog(tester);
    await tester.tap(find.text('Cancel ride'));
    await tester.pumpAndSettle();
    expect(backend.bodiesOf('POST /rides/9/cancel'), hasLength(1));
    expect(find.text('Ride details'), findsNothing);
  });

  testWidgets('a login never goes to another server', (tester) async {
    final backend = Backend({'GET /health': {'app': 'carp', 'places': 395}, 'POST /auth/logout': {'ok': true}});
    final app = await startApp(tester, backend, role: 'rider');
    Future<void> connectTo(String address) async {
      await tester.enterText(find.byType(TextField), address);
      await tester.tap(find.text('Test and save'));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Server address'));
    await tester.pumpAndSettle();
    await connectTo('http://test:3000');
    expect(app.user, isNotNull, reason: 'the same address keeps the login');

    await connectTo('http://stranger:3000');
    expect(find.textContaining('please log in again'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('New here? Create an account'), findsOneWidget);
    expect({for (final (host, login) in backend.logins) if (login != null) host}, {'test'});
    expect(backend.logins.where((login) => login.$1 == 'stranger'), isNotEmpty);
    expect(backend.bodiesOf('POST /auth/logout'), hasLength(1), reason: 'the old login ends on the old server');
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
  });

  testWidgets('a late answer to the last user does not touch the next one', (tester) async {
    final late = Completer<http.Response>();
    final api = ApiClient(baseUrl: 'http://test:3000', client: MockClient((_) => late.future))..token = 'first';
    var logouts = 0;
    api.onLoginExpired = () => logouts++;
    final answer = api.get('/rides');
    api.token = 'second';
    late.complete(http.Response('{"error": {"code": "NOT_LOGGED_IN", "message": "Please log in again."}}', 401));
    await expectLater(answer, throwsA(isA<ApiException>()));
    expect(logouts, 0);

    final app = await startApp(tester, Backend({}), role: 'rider');
    await app.updateUser({'user': {...user('driver'), 'id': 2}});
    expect(app.user!.id, 1);
  });

  test('a late answer from the last address says nothing about the new one', () async {
    final late = Completer<void>();
    final said = <bool>[];
    final client = MockClient((_) async {
      await late.future;
      throw http.ClientException('No route to host');
    });
    final api = ApiClient(baseUrl: 'http://home:3000', client: client)..onConnection = said.add;
    final answer = api.get('/config');
    api.baseUrl = 'https://university.example';
    late.complete();
    await expectLater(answer, throwsA(isA<ApiException>()));
    expect(said, isEmpty);
  });

  test('a phone that cannot store the login safely can still log in and out', () async {
    final store = SessionStore(BrokenStorage());
    await store.save('token', AppUser.fromJson(user('rider')));
    await store.clear();
    expect(await store.read(), isNull);
  });

  testWidgets('a tap on "New request" opens the requests', (tester) async {
    final app = await startApp(tester, Backend({}), role: 'driver');
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    app.tapped.value = const PushTap();
    await tester.pumpAndSettle();
    expect(find.text('No requests right now'), findsOneWidget);
  });
}
