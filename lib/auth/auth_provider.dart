import 'package:flutter/foundation.dart';
import '../core/api_client.dart';
import '../core/storage.dart';
import '../models/models.dart';

class AuthProvider extends ChangeNotifier {
  AppUser? user;
  bool loading = true;
  bool busy = false;
  String? error;

  bool get loggedIn => user != null;

  Future<void> restore() async {
    await ApiClient.I.loadBaseUrl();
    final token = await Storage.token;
    final u = await Storage.user;
    if (token != null && u != null) {
      ApiClient.I.setToken(token);
      user = AppUser.fromJson(u);
    }
    loading = false;
    notifyListeners();
  }

  Future<bool> login(
    String username,
    String password, {
    Future<bool> Function(AppUser user)? beforeCommit,
  }) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await ApiClient.I.loadBaseUrl();
      var r = await ApiClient.I.login(username.trim(), password);
      if (beforeCommit != null && !await beforeCommit(r.user)) {
        error = 'All required permissions must be enabled to sign in.';
        return false;
      }
      if (!r.user.isAdmin) {
        r = await ApiClient.I.activateStaffLogin(r.token);
      }
      await Storage.setToken(r.token);
      await Storage.setUser(r.user.toJson());
      ApiClient.I.setToken(r.token);
      user = r.user;
      return true;
    } catch (e) {
      error = ApiClient.errorMessage(e);
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    final token = await Storage.token;
    if (token != null) {
      try {
        await ApiClient.I.logoutSession(token);
      } catch (_) {}
    }
    ApiClient.I.setToken(null);
    await Storage.setToken(null);
    await Storage.setUser(null);
    await Storage.clearSession();
    user = null;
    error = null;
    notifyListeners();
  }
}
