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
      widthPixels: (map['widthPixels'] as num).toInt(),
      heightPixels: (map['heightPixels'] as num).toInt(),
      density: (map['density'] as num).toDouble(),
      densityDpi: (map['densityDpi'] as num).toInt(),
      refreshRate: (map['refreshRate'] as num).toDouble(),
      rotation: (map['rotation'] as num).toInt(),
      orientation: map['orientation'] as String,
      displayId: (map['displayId'] as num).toInt(),
      name: map['name'] as String,
      isHdr: map['isHdr'] as bool,
      totalDisplays: (map['totalDisplays'] as num).toInt(),
      allDisplays: all,
    );
  }

}
