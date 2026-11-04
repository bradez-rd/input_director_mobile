class ClientSystem {
  final String host;
  final int port;
  final int left;
  final int top;
  final int right;
  final int bottom;
  final bool isDirector;
  final bool isOnline;
  final bool isSkipped;
  final int selfMonitorIndex;

  const ClientSystem({
    required this.host,
    this.port = 31234,
    this.left = 0,
    this.top = 0,
    this.right = 18,
    this.bottom = 11,
    this.isDirector = false,
    this.isOnline = true,
    this.isSkipped = false,
    this.selfMonitorIndex = -1,
  });

  int get width => (right - left).abs();
  int get height => (bottom - top).abs();

  ClientSystem copyWith({
    String? host,
    int? port,
    int? left,
    int? top,
    int? right,
    int? bottom,
    bool? isDirector,
    bool? isOnline,
    bool? isSkipped,
    int? selfMonitorIndex,
  }) {
    return ClientSystem(
      host: host ?? this.host,
      port: port ?? this.port,
      left: left ?? this.left,
      top: top ?? this.top,
      right: right ?? this.right,
      bottom: bottom ?? this.bottom,
      isDirector: isDirector ?? this.isDirector,
      isOnline: isOnline ?? this.isOnline,
      isSkipped: isSkipped ?? this.isSkipped,
      selfMonitorIndex: selfMonitorIndex ?? this.selfMonitorIndex,
    );
  }

  factory ClientSystem.fromJson(Map<String, dynamic> json) {
    return ClientSystem(
      host: json['host'] as String? ?? 'Desconocido',
      port: json['port'] as int? ?? 31234,
      left: json['left'] as int? ?? 0,
      top: json['top'] as int? ?? 0,
      right: json['right'] as int? ?? 18,
      bottom: json['bottom'] as int? ?? 11,
      isDirector: json['isDirector'] as bool? ?? false,
      isOnline: json['isOnline'] as bool? ?? true,
      isSkipped: json['isSkipped'] as bool? ?? false,
      selfMonitorIndex: json['selfMonitorIndex'] as int? ?? -1,
    );
  }

  Map<String, dynamic> toJson() => {
        'host': host,
        'port': port,
        'left': left,
        'top': top,
        'right': right,
        'bottom': bottom,
        'isDirector': isDirector,
        'isOnline': isOnline,
        'isSkipped': isSkipped,
        'selfMonitorIndex': selfMonitorIndex,
      };
}
