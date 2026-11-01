import 'package:flutter/material.dart';

import '../../models/client_system.dart';
import '../../services/input_director_service.dart';
import '../../theme/app_theme.dart';
import '../widgets/system_monitor_grid.dart';

class SystemsTab extends StatelessWidget {
  final InputDirectorService service;

  const SystemsTab({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    final state = service.state;
    final isConnected = service.isConnected;
    final currentProfile = service.profiles.isNotEmpty
        ? service.profiles.first
        : null;

    final clients = currentProfile?.clients ?? [];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // CuadrÃ­cula interactiva de monitores
        SystemMonitorGrid(service: service),
        const SizedBox(height: 16),

        // Tarjeta de Control del Modo Espejo (Mirror Mode)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(
            color: state.isMirrored
                ? AppTheme.warning.withValues(alpha: 0.1)
                : AppTheme.surface,
            customBorder: Border.all(
              color: state.isMirrored
                  ? AppTheme.warning
                  : AppTheme.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.copy_rounded,
                        color: state.isMirrored
                            ? AppTheme.warning
                            : Colors.white70,
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Modo Espejo (Mirror Input)',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            state.isMirrored
                                ? 'Activo Â· El ratÃ³n y teclado se replican en todos los equipos'
                                : 'Inactivo Â· Control individual por pantalla',
                            style: TextStyle(
                              fontSize: 11,
                              color: state.isMirrored
                                  ? AppTheme.warning
                                  : Colors.white54,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: state.isMirrored
                          ? AppTheme.warning
                          : AppTheme.surfaceVariant,
                      foregroundColor:
                          state.isMirrored ? Colors.black : Colors.white,
                    ),
                    onPressed: isConnected
                        ? () {
                            if (state.isMirrored) {
                              service.switchControlToLocal();
                            } else {
                              service.switchToMirrorMode();
                            }
                          }
                        : null,
                    child: Text(
                      state.isMirrored
                          ? 'Detener Espejo'
                          : 'Iniciar Espejo',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Listado detallado de Sistemas Clientes
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Sistemas Clientes Configurados',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded, size: 20),
              onPressed: isConnected ? () => service.refreshProfiles() : null,
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Ficha del Director
        _buildSystemCard(
          context,
          system: const ClientSystem(
            host: 'DIRECTOR (PC Local)',
            isDirector: true,
          ),
          isCurrentFocus: state.isLocal && !state.isMirrored,
          onFocus: () => service.switchControlToLocal(),
        ),

        // Fichas de cada Cliente
        if (clients.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                'No se detectaron clientes en el perfil activo.\nConÃ©ctate al puente para sincronizar la configuraciÃ³n.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
              ),
            ),
          )
        else
          ...clients.map(
            (client) => _buildSystemCard(
              context,
              system: client,
              isCurrentFocus: state.focusLocation.toLowerCase() ==
                      client.host.toLowerCase() &&
                  !state.isMirrored,
              onFocus: () => service.switchControlToClient(client.host),
            ),
          ),
      ],
    );
  }

  Widget _buildSystemCard(
    BuildContext context, {
    required ClientSystem system,
    required bool isCurrentFocus,
    required VoidCallback onFocus,
  }) {
    final isConnected = service.isConnected;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.glassCard(
        color: isCurrentFocus
            ? AppTheme.primary.withValues(alpha: 0.15)
            : AppTheme.surface,
        customBorder: Border.all(
          color: isCurrentFocus ? AppTheme.primary : AppTheme.border,
          width: isCurrentFocus ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isCurrentFocus
                  ? AppTheme.primary.withValues(alpha: 0.2)
                  : AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              system.isDirector
                  ? Icons.laptop_windows_rounded
                  : Icons.desktop_windows_rounded,
              color: isCurrentFocus ? AppTheme.primaryAccent : Colors.white70,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      system.host,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isCurrentFocus)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.primary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'CON FOCO',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: Colors.black,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Puerto: ${system.port} Â· Monitor: [${system.left}, ${system.top}] a [${system.right}, ${system.bottom}]',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.arrow_forward_rounded, size: 14),
            label: const Text('Pasar Foco'),
            style: ElevatedButton.styleFrom(
              backgroundColor: isCurrentFocus
                  ? AppTheme.primary
                  : AppTheme.surfaceVariant,
              foregroundColor:
                  isCurrentFocus ? Colors.black : Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
            onPressed: isConnected ? onFocus : null,
          ),
        ],
      ),
    );
  }
}
