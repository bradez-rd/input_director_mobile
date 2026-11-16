class DiscoveredDevice {
  final String host;
  final int port;
  final String name;
  final String? guidHex;
  final DateTime lastSeen;
  final bool isPaired;

  const DiscoveredDevice({
    required this.host,
    this.port = 31234,
    required this.name,
    this.guidHex,
    required this.lastSeen,
    this.isPaired = false,
  });

  DiscoveredDevice copyWith({
    String? host,
    int? port,
    String? name,
    String? guidHex,
    DateTime? lastSeen,
    bool? isPaired,
  }) {
    return DiscoveredDevice(
      host: host ?? this.host,
      port: port ?? this.port,
      name: name ?? this.name,
      guidHex: guidHex ?? this.guidHex,
      lastSeen: lastSeen ?? this.lastSeen,
      isPaired: isPaired ?? this.isPaired,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DiscoveredDevice &&
          runtimeType == other.runtimeType &&
          host == other.host &&
          port == other.port;

  @override
  int get hashCode => Object.hash(host, port);
}
