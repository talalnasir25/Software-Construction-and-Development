import 'dart:async';

import 'package:flutter/material.dart';

import '../data/api_client.dart';
import '../data/location_sharing.dart';
import '../data/push.dart';
import '../data/server_settings.dart';
import '../data/session_store.dart';
import '../domain/account.dart';
import '../domain/rules.dart';
import '../theme/theme_controller.dart';

/// What the whole app shares: the connection to the PC, the logged-in user and the theme.
class AppState extends ChangeNotifier {
  AppState({ApiClient? api, ThemeController? theme})
      : api = api ?? ApiClient(),
        theme = theme ?? ThemeController() {
    this.theme.addListener(notifyListeners); // rebuild screens when the theme flips
    this.api
      ..onLoginExpired = _forgetUser
      ..onConnection = _connectionChanged;
    _push
      ..onId = _sendPushId
      ..onTap = ((tap) => tapped.value = tap)
      ..onMessage = _showMessage;
  }

  /// Reads what was saved on this phone: server address, login and theme.
  static Future<AppState> load() async {
    final app = AppState(api: ApiClient(baseUrl: await ServerSettings.load()), theme: await ThemeController.load());
    if (await app._session.read() case (final token, final user)?) {
      app.api.token = token;
      app.user = user;
    }
    unawaited(app._push.resume());
    if (app.hasServer) unawaited(app._refresh());
    return app;
  }

  final ApiClient api;
  final ThemeController theme;

  /// Only for drivers. HomeShell keeps it going.
  late final sharing = LocationSharing(api);
  final _session = const SessionStore();

  /// Lets the app close open pages after logging in or out.
  final navigator = GlobalKey<NavigatorState>();

  final messenger = GlobalKey<ScaffoldMessengerState>();

  /// Goes up whenever a ride changes in this app, so open lists reload at once.
  final changes = ValueNotifier<int>(0);

  AppUser? user;
  Rules? rules;

  bool get hasServer => api.baseUrl.isNotEmpty;

  void ridesChanged() => changes.value++;

  // ------------------------------------------------------------- Connection

  /// False while the PC can't be reached.
  final isOnline = ValueNotifier<bool>(true);
  bool _isTrying = false;

  void _connectionChanged(bool online) {
    if (online == isOnline.value) return;
    isOnline.value = online;
    if (online) {
      ridesChanged(); // open pages load again
    } else if (!_isTrying) {
      unawaited(_tryAgain());
    }
  }

  /// Asks every few seconds until the PC is back.
  Future<void> _tryAgain() async {
    _isTrying = true;
    while (!isOnline.value) {
      await Future<void>.delayed(const Duration(seconds: 5));
      await _refresh();
    }
    _isTrying = false;
  }

  /// Tries an address and saves it if Carp answers there. Returns the number of
  /// places in the database.
  Future<int> connect(String address) async {
    final answer = await api.at(address).get('/health');
    if (answer['app'] != 'carp') throw const ApiException('Something else is running at this address, not Carp.');
    if (address != api.baseUrl && user != null) {
      // A login belongs to the server that gave it. No other server may get to see it.
      (api.at(api.baseUrl)..token = api.token).post('/auth/logout').ignore();
      await _forgetUser(closePages: false);
    }
    api.baseUrl = address;
    await ServerSettings.save(address);
    unawaited(_refresh());
    return answer['places'] as int;
  }

  /// Gets the newest rules and profile. Without a connection the saved ones stay.
  Future<void> _refresh() async {
    try {
      final config = await api.get('/config');
      rules = Rules.fromJson(config);
      notifyListeners();
      if (user != null) await updateUser(await api.get('/me'));
      await _push.update(config['firebase'] as Map<String, dynamic>?);
      if (user != null) await _startPushes();
    } on ApiException {
      // Every page shows its own message when it can't load.
    }
  }

  // ----------------------------------------------------------- Notifications

  final _push = Push();

  /// The notification that the user tapped. HomeShell opens the page and sets this back to null.
  final tapped = ValueNotifier<PushTap?>(null);

  Future<void> _startPushes() async {
    await _push.askPermission();
    await _sendPushId();
  }

  /// Without this, the backend does not know where to send this user's notifications.
  Future<void> _sendPushId() async {
    if (_push.id == null || user == null) return;
    try {
      await api.put('/me/phone', body: {'pushId': _push.id});
    } on ApiException {
      // The next start, or the next time the PC answers, tries it again.
    }
  }

  /// Android shows nothing while the app is open, so the app does it.
  void _showMessage(String title, PushTap tap) {
    if (user == null) return;
    ridesChanged();
    messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(title),
        action: SnackBarAction(label: 'Open', onPressed: () => tapped.value = tap),
      ));
  }

  // ----------------------------------------------------------------- Account

  Future<void> login(String email, String password) async =>
      _rememberUser(await api.post('/auth/login', body: {'email': email, 'password': password}));

  Future<void> signUp({
    required String name,
    required String email,
    required String phone,
    required String password,
    required Role role,
    Vehicle? vehicle,
  }) async =>
      _rememberUser(await api.post('/auth/signup', body: {
        'name': name,
        'email': email,
        'phone': phone,
        'password': password,
        'role': role.name,
        'vehicle': ?vehicle?.toJson(),
      }));

  /// Sends a code by email. Returns it only for a demo account, which has no mailbox.
  Future<String?> sendResetCode(String email) async =>
      (await api.post('/auth/forgot', body: {'email': email}))['demoCode'] as String?;

  /// Saves a new password and logs in with it.
  Future<void> resetPassword(String email, String code, String password) async =>
      _rememberUser(await api.post('/auth/reset', body: {'email': email, 'code': code, 'password': password}));

  Future<void> logout() async {
    try {
      await api.post('/auth/logout');
    } on ApiException {
      // Without a connection the login ends on this phone only.
    }
    await _forgetUser();
  }

  /// Takes over a changed profile from an answer like { "user": {...} }.
  Future<void> updateUser(Map<String, dynamic> answer) async {
    final changed = AppUser.fromJson(answer['user'] as Map<String, dynamic>);
    if (changed.id != user?.id) return; // logged out in the meantime, or somebody else is logged in
    user = changed;
    notifyListeners();
    await _session.save(api.token!, user!);
  }

  Future<void> _rememberUser(Map<String, dynamic> answer) async {
    final token = answer['token'] as String;
    api.token = token;
    user = AppUser.fromJson(answer['user'] as Map<String, dynamic>);
    await _session.save(token, user!);
    _closePages();
    notifyListeners();
    unawaited(_startPushes());
  }

  Future<void> _forgetUser({bool closePages = true}) async {
    api.token = null;
    user = null;
    if (closePages) _closePages();
    notifyListeners();
    await _session.clear();
  }

  void _closePages() => navigator.currentState?.popUntil((page) => page.isFirst);
}

/// Makes [AppState] available to every widget: `AppScope.of(context)`.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Read without rebuilding when it changes (for button callbacks).
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
