import 'package:intl/intl.dart';

String timeAgo(DateTime? t) {
  if (t == null) return 'never';
  final s = DateTime.now().toUtc().difference(t.toUtc()).inSeconds;
  if (s < 5) return 'just now';
  if (s < 60) return '${s}s ago';
  if (s < 3600) return '${s ~/ 60}m ago';
  if (s < 86400) return '${s ~/ 3600}h ago';
  return '${s ~/ 86400}d ago';
}

String statusLabel(String s) {
  switch (s) {
    case 'live':
      return 'Live';
    case 'offline':
      return 'Offline';
    case 'location_off':
      return 'Location off';
    case 'disabled':
      return 'Disabled';
    default:
      return 'Off duty';
  }
}

String fmtDateTime(DateTime t) => DateFormat('d MMM, h:mm a').format(t.toLocal());

String fmtDuration(Duration d) {
  final h = d.inHours.toString().padLeft(2, '0');
  final m = (d.inMinutes % 60).toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}
