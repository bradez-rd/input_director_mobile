class PairedDevice {
  final String id;
  final String name;
  final String host;
  final int port;
  final String clientName;
  final DateTime? lastConnected;
  final bool autoConnect;
  final bool isOnline;
  final bool isConnected;

  const PairedDevice({
    required this.id,
    required this.name,
    required this.host,
    this.port = 31234,
    this.clientName = 'TABLET-ID',
    this.lastConnected,
    this.autoConnect = true,
    this.isOnline = false,
    this.isConnected = false,
  });

  PairedDevice copyWith({
    String? id,
    String? name,
    String? host,
    int? port,
    String? clientName,
    DateTime? lastConnected,
    bool? autoConnect,
    bool? isOnline,
    bool? isConnected,
  }) {
    return PairedDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      host: host ?? this.host,
      port: port ?? this.port,
      clientName: clientName ?? this.clientName,
      lastConnected: lastConnected ?? this.lastConnected,
      autoConnect: autoConnect ?? this.autoConnect,
      isOnline: isOnline ?? this.isOnline,
      isConnected: isConnected ?? this.isConnected,
    );
  }

  factory PairedDevice.fromJson(Map<String, dynamic> json) {
    return PairedDevice(
      id: json['id'] as String? ?? json['host'] as String? ?? 'dev_${DateTime.now().millisecondsSinceEpoch}',
      name: json['name'] as String? ?? json['host'] as String? ?? 'Dispositivo',
      host: json['host'] as String? ?? '127.0.0.1',
      port: json['port'] as int? ?? 31234,
      clientName: json['clientName'] as String? ?? 'TABLET-ID',
      lastConnected: json['lastConnected'] != null
          ? DateTime.tryParse(json['lastConnected'] as String)
          : null,
      autoConnect: json['autoConnect'] as bool? ?? true,
      isOnline: json['isOnline'] as bool? ?? false,
      isConnected: false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'host': host,
        'port': port,
        'clientName': clientName,
        'lastConnected': lastConnected?.toIso8601String(),
        'autoConnect': autoConnect,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PairedDevice &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
