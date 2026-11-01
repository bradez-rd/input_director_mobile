class AndroidDisplayInfo {
  final int widthPixels;
  final int heightPixels;
  final double density;
  final int densityDpi;
  final double refreshRate;
  final int rotation;
  final String orientation;
  final int displayId;
  final String name;
  final bool isHdr;
  final int totalDisplays;
  final List<Map<String, dynamic>> allDisplays;

  const AndroidDisplayInfo({
    required this.widthPixels,
    required this.heightPixels,
    required this.density,
    required this.densityDpi,
    required this.refreshRate,
    required this.rotation,
    required this.orientation,
    required this.displayId,
    required this.name,
    required this.isHdr,
    required this.totalDisplays,
    this.allDisplays = const [],
  });

  factory AndroidDisplayInfo.fromMap(
    Map<String, dynamic> map, [
    List<Map<String, dynamic>> all = const [],
  ]) {
    return AndroidDisplayInfo(
      widthPixels: (map['widthPixels'] as num?)?.toInt() ?? 1080,
      heightPixels: (map['heightPixels'] as num?)?.toInt() ?? 2400,
      density: (map['density'] as num?)?.toDouble() ?? 2.6,
      densityDpi: (map['densityDpi'] as num?)?.toInt() ?? 420,
      refreshRate: (map['refreshRate'] as num?)?.toDouble() ?? 60.0,
      rotation: (map['rotation'] as num?)?.toInt() ?? 0,
      orientation: map['orientation'] as String? ?? 'portrait',
      displayId: (map['displayId'] as num?)?.toInt() ?? 0,
      name: map['name'] as String? ?? 'Pantalla Principal',
      isHdr: map['isHdr'] as bool? ?? false,
      totalDisplays: (map['totalDisplays'] as num?)?.toInt() ?? 1,
      allDisplays: all,
    );
  }

  factory AndroidDisplayInfo.fallback() {
    return const AndroidDisplayInfo(
      widthPixels: 1080,
      heightPixels: 2400,
      density: 2.6,
      densityDpi: 420,
      refreshRate: 60.0,
      rotation: 0,
      orientation: 'portrait',
      displayId: 0,
      name: 'Pantalla Local',
      isHdr: false,
      totalDisplays: 1,
    );
  }
}
