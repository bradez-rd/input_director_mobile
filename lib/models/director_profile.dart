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

  factory DirectorProfile.sample() {
    return const DirectorProfile(
      name: 'Profile #1',
      cursorWrapAround: true,
      directorMonitor: ClientSystem(
        host: 'DIRECTOR (Local)',
        isDirector: true,
        left: 0,
        top: 0,
        right: 18,
        bottom: 11,
      ),
      clients: [
        ClientSystem(
          host: 'win-4ns65gb0t6h',
          port: 31234,
          left: 18,
          top: 0,
          right: 36,
          bottom: 11,
        ),
      ],
    );
  }
}
