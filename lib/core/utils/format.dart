const monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _two(int v) => v.toString().padLeft(2, '0');

String formatTime(DateTime t) {
  final l = t.toLocal();
  return '${_two(l.hour)}:${_two(l.minute)}:${_two(l.second)}';
}

String formatHourMinute(DateTime t) => formatTime(t).substring(0, 5);

String formatDate(DateTime t) {
  final l = t.toLocal();
  return '${monthNames[l.month - 1]} ${l.day}, ${l.year}';
}

String formatRelative(DateTime t, DateTime now) {
  final s = now.difference(t).inSeconds.clamp(0, 1 << 40);
  if (s < 60) return '${s}s ago';
  if (s < 3600) return '${s ~/ 60}m ago';
  if (s < 86400) return '${s ~/ 3600}h ago';
  return '${s ~/ 86400}d ago';
}

String formatDateTime(DateTime t) => '${formatDate(t)} · ${formatTime(t)}';
