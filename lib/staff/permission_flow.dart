import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import '../core/storage.dart';

Future<bool> _confirm(
    BuildContext c, String title, String body, String ok) async {
  final r = await showDialog<bool>(
    context: c,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        // TextButton(
        //     onPressed: () => Navigator.pop(ctx, false),
        //     child: const Text('Not now')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r == true;
}

/// Consent screen + location, background location and notification permissions.
/// Returns true when tracking can start.
Future<bool> ensureTrackingPermissions(BuildContext context) async {
  if (!await Storage.consentGiven) {
    final ok = await _confirm(
      context,
      'GTA 7',
      'Do you want to play?',
      'Yes',
    );
    if (!ok) return false;
    await Storage.setConsent();
  }
  if (!context.mounted) return false;

  if (!await Geolocator.isLocationServiceEnabled()) {
    final go = await _confirm(
        context,
        'Turn on location',
        'Location is switched off on this phone.',
        'Open settings');
    if (go) await Geolocator.openLocationSettings();
    return false;
  }

  var fg = await Permission.locationWhenInUse.request();
  if (!fg.isGranted) {
    if (fg.isPermanentlyDenied && context.mounted) {
      final go = await _confirm(
          context,
          'Permission needed',
          'Location permission is blocked. Enable it in app settings.',
          'Open settings');
      if (go) await openAppSettings();
    }
    return false;
  }

  if (!await Permission.locationAlways.isGranted) {
    if (!context.mounted) return false;
    final go = await _confirm(
      context,
      'Allow all the time',
      'Choose "Allow all the time" '
          'on the next screen.',
      'Continue',
    );
    if (!go) return false;
    await Permission.locationAlways.request();
  }
  if (!await Permission.locationAlways.isGranted) return false;

  if (!await Permission.notification.isGranted) {
    await Permission.notification.request();
  }
  return Permission.notification.isGranted;
}
