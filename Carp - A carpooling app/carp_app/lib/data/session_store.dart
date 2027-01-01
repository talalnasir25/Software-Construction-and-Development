import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/account.dart';

/// Keeps the login on the phone, encrypted, so the user stays logged in. On a phone that
/// can't do that, Carp works too: the user only has to log in again at the next start.
class SessionStore {
  const SessionStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;
  static const _key = 'carp.login';

  /// The saved token and user, or null if nobody is logged in.
  Future<(String, AppUser)?> read() async {
    try {
      final saved = await _storage.read(key: _key);
      if (saved == null) return null;
      final json = jsonDecode(saved) as Map<String, dynamic>;
      return (json['token'] as String, AppUser.fromJson(json['user'] as Map<String, dynamic>));
    } catch (_) {
      return null; // unreadable, for example after an app update: just log in again
    }
  }

  Future<void> save(String token, AppUser user) =>
      _try(() => _storage.write(key: _key, value: jsonEncode({'token': token, 'user': user.toJson()})));

  Future<void> clear() => _try(() => _storage.delete(key: _key));

  Future<void> _try(Future<void> Function() action) async {
    try {
      await action();
    } on Exception {
      // Android's safe storage has a problem on this phone.
    }
  }
}
