import 'api_client.dart';

/// Looks up place names one at a time (the server limits geocoding to ~1/sec)
/// and remembers results for the life of the app.
class PlaceResolver {
  static final Map<String, String> _cache = {};
  static final Map<String, Future<String?>> _pending = {};
  static Future<void> _tail = Future.value();

  static String _key(double lat, double lng) =>
      '${lat.toStringAsFixed(4)},${lng.toStringAsFixed(4)}';

  /// Already-known name, if any (no network).
  static String? peek(double? lat, double? lng) =>
      (lat == null || lng == null) ? null : _cache[_key(lat, lng)];

  /// Remember a name the server already sent us.
  static void remember(double? lat, double? lng, String? name) {
    if (lat == null || lng == null || name == null || name.isEmpty) return;
    _cache[_key(lat, lng)] = name;
  }

  static Future<String?> resolve(double? lat, double? lng) {
    if (lat == null || lng == null) return Future.value(null);
    final k = _key(lat, lng);
    final hit = _cache[k];
    if (hit != null) return Future.value(hit);
    final running = _pending[k];
    if (running != null) return running;

    final f = _tail.then((_) async {
      final again = _cache[k];
      if (again != null) return again;
      try {
        final r = await ApiClient.I.geocode(lat, lng);
        if (r.place != null && r.place!.isNotEmpty) _cache[k] = r.place!;
        return r.place;
      } catch (_) {
        return null;
      }
    });
    _tail = f.then((_) {}, onError: (_) {});
    _pending[k] = f;
    f.whenComplete(() => _pending.remove(k));
    return f;
  }
}
