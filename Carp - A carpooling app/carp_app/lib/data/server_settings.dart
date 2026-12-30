import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the address of the PC that runs the backend. It is saved on the
/// phone and not built into the app, so it can change without a new APK.
class ServerSettings {
  static const _key = 'carp.server';

  static Future<String> load() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key) ?? '';
  }

  static Future<void> save(String address) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, address);
  }

  /// Turns what the user typed into a full address, or null if that's impossible.
  /// "192.168.1.10" becomes "http://192.168.1.10:3000".
  static String? clean(String typed) {
    var text = typed.trim();
    if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;
    final isTunnel = text.toLowerCase().contains('trycloudflare.com');
    if (!text.contains('://')) text = '${isTunnel ? 'https' : 'http'}://$text';

    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty || !(uri.isScheme('http') || uri.isScheme('https'))) return null;
    if (uri.isScheme('http') && !uri.hasPort) return uri.replace(port: 3000).origin;
    return uri.origin;
  }
}
