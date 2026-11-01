enum NativeLogLevel { info, success, warning, error }

class NativeLogEntry {
  final DateTime timestamp;
  final NativeLogLevel level;
  final String message;

  const NativeLogEntry({
    required this.timestamp,
    required this.level,
    required this.message,
  });
}
