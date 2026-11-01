import 'package:flutter/material.dart';

import '../../models/client_system.dart';
import '../../services/input_director_service.dart';
import '../../theme/app_theme.dart';

class SystemMonitorGrid extends StatelessWidget {
  final InputDirectorService service;

  const SystemMonitorGrid({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    final state = service.state;
    final currentProfile = service.profiles.isNotEmpty
        ? service.profiles.first
        : null;

    final director = currentProfile?.directorMonitor ??
        const ClientSystem(host: 'DIRECTOR (Local)', isDirector: true);
    final clients = currentProfile?.clients ?? [];

    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surfaceVariant.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'DisposiciÃ³n de Pantallas (Grid)',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    'Toca una pantalla para pasar el control',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Vista en cuadrÃ­cula interactiva de monitores
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  // Monitor Director
                  _buildMonitorCard(
                    context,
                    system: director,
                    isFocused: state.isLocal && !state.isMirrored,
                    onTap: () => service.switchControlToLocal(),
                  ),
                  // Monitores de Clientes
                  ...clients.map(
                    (client) => _buildMonitorCard(
                      context,
                      system: client,
                      isFocused: state.focusLocation.toLowerCase() ==
                              client.host.toLowerCase() &&
                          !state.isMirrored,
                      onTap: () => service.switchControlToClient(client.host),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMonitorCard(
    BuildContext context, {
    required ClientSystem system,
    required bool isFocused,
    required VoidCallback onTap,
  }) {
    final isConnected = service.isConnected;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: isConnected ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: 170,
        height: 125,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isFocused
              ? AppTheme.primary.withValues(alpha: 0.22)
              : AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isFocused ? AppTheme.primary : AppTheme.border,
            width: isFocused ? 2 : 1,
          ),
          boxShadow: isFocused
              ? [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  system.isDirector
                      ? Icons.laptop_windows_rounded
                      : Icons.desktop_windows_rounded,
                  size: 20,
                  color: isFocused ? AppTheme.primaryAccent : Colors.white60,
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isFocused
                        ? AppTheme.primary
                        : AppTheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    isFocused
                        ? 'ACTIVO'
                        : (system.isDirector ? 'DIRECTOR' : 'CLIENTE'),
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: isFocused ? Colors.black : Colors.white70,
                    ),
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  system.host,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  'Coord: [${system.left}, ${system.top}] â†’ [${system.right}, ${system.bottom}]',
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
