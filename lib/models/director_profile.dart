import 'package:xml/xml.dart';
import 'client_system.dart';

class DirectorProfile {
  final String name;
  final bool cursorWrapAround;
  final ClientSystem directorMonitor;
  final List<ClientSystem> clients;

  const DirectorProfile({
    required this.name,
    this.cursorWrapAround = true,
    required this.directorMonitor,
    required this.clients,
  });

  /// Parses the first (or active) profile from an Input Director XML config.
  factory DirectorProfile.fromXml(String xmlContent, {String? selfHost}) {
    final profiles = parseAllFromXml(xmlContent, selfHost: selfHost);
    if (profiles.isEmpty) {
      throw FormatException('No profiles found in XML config');
    }
    // Try to use the ActiveProfile attribute (1-based) to pick the right one.
    final document = XmlDocument.parse(xmlContent);
    final profilesElement =
        document.findAllElements('Profiles').firstOrNull;
    if (profilesElement != null) {
      final activeAttr = profilesElement.getAttribute('ActiveProfile');
      if (activeAttr != null) {
        final activeIndex = int.tryParse(activeAttr);
        if (activeIndex != null && activeIndex >= 1 && activeIndex <= profiles.length) {
          return profiles[activeIndex - 1];
        }
      }
    }
    return profiles.first;
  }

  /// Parses all profiles from an Input Director XML config string.
  static List<DirectorProfile> parseAllFromXml(String xmlContent,
      {String? selfHost}) {
    final document = XmlDocument.parse(xmlContent);
    final profileElements = document.findAllElements('Profile');

    final List<DirectorProfile> results = [];

    for (final profileEl in profileElements) {
      final name = profileEl.getAttribute('Name') ?? 'Unknown Profile';
      final cursorWrapAround =
          profileEl.getAttribute('CursorWrapAround')?.toLowerCase() == 'true';

      // Parse the director monitor layout
      final directorLayoutEl =
          profileEl.findAllElements('DirectorMonitorLayout').firstOrNull;
      ClientSystem directorMonitor;
      if (directorLayoutEl != null) {
        final monitorEl = directorLayoutEl.findAllElements('Monitor').firstOrNull;
        directorMonitor = ClientSystem(
          host: 'DIRECTOR (Local)',
          isDirector: true,
          left: int.tryParse(monitorEl?.getAttribute('left') ?? '0') ?? 0,
          top: int.tryParse(monitorEl?.getAttribute('top') ?? '0') ?? 0,
          right: int.tryParse(monitorEl?.getAttribute('right') ?? '18') ?? 18,
          bottom: int.tryParse(monitorEl?.getAttribute('bottom') ?? '11') ?? 11,
        );
      } else {
        directorMonitor = const ClientSystem(
          host: 'DIRECTOR (Local)',
          isDirector: true,
        );
      }

      // Parse client systems
      final clientElements = profileEl.findAllElements('Client');
      final List<ClientSystem> clients = [];
      int clientIndex = 0;

      for (final clientEl in clientElements) {
        final host = clientEl.getAttribute('host') ?? 'Unknown';
        final port = int.tryParse(clientEl.getAttribute('port') ?? '31234') ?? 31234;

        final monitorLayoutEl =
            clientEl.findAllElements('MonitorLayout').firstOrNull;
        final monitorEl =
            monitorLayoutEl?.findAllElements('Monitor').firstOrNull;

        final left = int.tryParse(monitorEl?.getAttribute('left') ?? '0') ?? 0;
        final top = int.tryParse(monitorEl?.getAttribute('top') ?? '0') ?? 0;
        final right = int.tryParse(monitorEl?.getAttribute('right') ?? '18') ?? 18;
        final bottom = int.tryParse(monitorEl?.getAttribute('bottom') ?? '11') ?? 11;

        final selfIndex = selfHost != null && host == selfHost ? clientIndex : -1;

        clients.add(ClientSystem(
          host: host,
          port: port,
          left: left,
          top: top,
          right: right,
          bottom: bottom,
          selfMonitorIndex: selfIndex,
        ));

        clientIndex++;
      }

      results.add(DirectorProfile(
        name: name,
        cursorWrapAround: cursorWrapAround,
        directorMonitor: directorMonitor,
        clients: clients,
      ));
    }

    return results;
  }

}
