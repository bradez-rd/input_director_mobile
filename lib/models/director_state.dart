class DirectorState {
  final bool isConnected;
  final bool isEnabled;
  final String focusLocation;
  final bool isMirrored;
  final String hostName;
  final String activeProfile;
  final int latencyMs;
  final String statusMessage;
  final DateTime lastUpdated;

  const DirectorState({
    this.isConnected = false,
    this.isEnabled = true,
    this.focusLocation = 'LOCAL',
    this.isMirrored = false,
    this.hostName = '',
    this.activeProfile = 'Profile #1',
    this.latencyMs = 0,
    this.statusMessage = 'Desconectado',
    required this.lastUpdated,
  });

  bool get isLocal => focusLocation == 'LOCAL';

  DirectorState copyWith({
    bool? isConnected,
    bool? isEnabled,
    String? focusLocation,
    bool? isMirrored,
    String? hostName,
    String? activeProfile,
    int? latencyMs,
    String? statusMessage,
    DateTime? lastUpdated,
  }) {
    return DirectorState(
      isConnected: isConnected ?? this.isConnected,
      isEnabled: isEnabled ?? this.isEnabled,
      focusLocation: focusLocation ?? this.focusLocation,
      isMirrored: isMirrored ?? this.isMirrored,
      hostName: hostName ?? this.hostName,
      activeProfile: activeProfile ?? this.activeProfile,
      latencyMs: latencyMs ?? this.latencyMs,
      statusMessage: statusMessage ?? this.statusMessage,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  static DirectorState initial() => DirectorState(
        lastUpdated: DateTime.now(),
      );
}
