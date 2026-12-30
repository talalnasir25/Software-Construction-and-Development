import 'package:flutter/widgets.dart';

import '../data/api_client.dart';
import '../data/carp_repository.dart';
import '../data/server_settings.dart';
import '../domain/models.dart';
import '../theme/theme_controller.dart';

enum AppMode { rider, driver }

/// Who is logged in and which mode they use. Shared by the whole app.
class AppState extends ChangeNotifier {
  AppState(this.repo, {ThemeController? theme, ApiClient? api})
      : theme = theme ?? ThemeController(),
        api = api ?? ApiClient() {
    this.theme.addListener(notifyListeners); // rebuild screens when the theme flips
  }

  final CarpRepository repo;
  final ApiClient api;
  final ThemeController theme;
  AppUser? user;
  AppMode mode = AppMode.rider;

  bool get isDriver => mode == AppMode.driver;

  /// Tries an address and saves it if Carp answers there. Returns the number of
  /// places in the database.
  Future<int> connect(String address) async {
    final answer = await ApiClient(baseUrl: address).get('/health');
    if (answer['app'] != 'carp') throw const ApiException('Something else is running at this address, not Carp.');
    api.baseUrl = address;
    await ServerSettings.save(address);
    return answer['places'] as int;
  }

  void signIn(AppUser u, {AppMode? asMode}) {
    user = u;
    // Users with a vehicle start in driver mode, everyone else as rider.
    mode = asMode ?? (u.vehicleType != null ? AppMode.driver : AppMode.rider);
    notifyListeners();
  }

  void setMode(AppMode m) {
    mode = m;
    notifyListeners();
  }

  void signOut() {
    user = null;
    notifyListeners();
  }
}

/// Makes [AppState] available to every widget: `AppScope.of(context)`.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Read without rebuilding when it changes (for button callbacks).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
