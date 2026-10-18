library;

/// Small formatting helpers shared by screens.

/// 90 -> "01:30", 300 -> "05:00".
String formatDuration(int totalSeconds) {
  final clamped = totalSeconds < 0 ? 0 : totalSeconds;
  final m = (clamped ~/ 60).toString().padLeft(2, '0');
  final s = (clamped % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// 2026-10-03 23:32 -> "03/10/2026".
String formatDate(DateTime date) {
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  return '$d/$m/${date.year}';
}

/// 6.5 -> "6.5", 0 -> "–".
String formatBand(double band) =>
    band <= 0 ? '–' : band.toStringAsFixed(1);

/// 78.0 -> "78%", 0 -> "–".
String formatPercent(double percent) =>
    percent <= 0 ? '–' : '${percent.round()}%';
