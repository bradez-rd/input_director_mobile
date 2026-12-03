import 'package:flutter/material.dart';

import '../../models/client_system.dart';
import '../../services/input_director_service.dart';
import '../../theme/app_theme.dart';

/// Cuadrícula interactiva que muestra la disposición espacial de los monitores
/// tal como están registrados en el perfil de Input Director.
///
/// Los monitores se posicionan usando sus coordenadas de cuadrícula
/// (left, top, right, bottom) del XML de configuración de Input Director,
/// mostrando la disposición real como aparece en "Director Monitor Setup".
class SystemMonitorGrid extends StatelessWidget {
  final InputDirectorService service;

  const SystemMonitorGrid({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    final state = service.state;
    final currentProfile = service.profiles.isNotEmpty
        ? service.profiles.first
        : null;

    if (currentProfile == null) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('No hay un perfil de monitores importado.'),
      );
    }

    final director = currentProfile.directorMonitor;
    final clients = currentProfile.clients;

    // Reunir todos los sistemas con sus coordenadas de cuadrícula
    final allSystems = <ClientSystem>[director, ...clients];

    // Calcular bounding box global para normalizar posiciones
    int minLeft = director.left;
    int minTop = director.top;
    int maxRight = director.right;
    int maxBottom = director.bottom;

    for (final sys in allSystems) {
      if (sys.left < minLeft) minLeft = sys.left;
      if (sys.top < minTop) minTop = sys.top;
      if (sys.right > maxRight) maxRight = sys.right;
      if (sys.bottom > maxBottom) maxBottom = sys.bottom;
    }

    final totalGridWidth = (maxRight - minLeft).abs();
    final totalGridHeight = (maxBottom - minTop).abs();

    return LayoutBuilder(
      builder: (context, constraints) {
        final containerWidth = constraints.maxWidth - 32; // padding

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
                    'Disposición de Pantallas (Grid)',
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
              // Vista proporcional basada en coordenadas reales de Input Director
              if (totalGridWidth > 0 && totalGridHeight > 0)
                SizedBox(
                  width: containerWidth,
                  height: containerWidth *
                      (totalGridHeight / totalGridWidth).clamp(0.3, 0.8),
                  child: Stack(
                    children: allSystems.map((sys) {
                      // Calcular posición y tamaño proporcional
                      final relLeft =
                          (sys.left - minLeft) / totalGridWidth;
                      final relTop =
                          (sys.top - minTop) / totalGridHeight;
                      final relWidth = sys.width / totalGridWidth;
                      final relHeight = sys.height / totalGridHeight;

                      final areaWidth = containerWidth;
                      final areaHeight = containerWidth *
                          (totalGridHeight / totalGridWidth)
                              .clamp(0.3, 0.8);

                      final bool isFocused;
                      if (sys.isDirector) {
                        isFocused = state.isLocal && !state.isMirrored;
                      } else {
                        isFocused = state.focusLocation.toLowerCase() ==
                                sys.host.toLowerCase() &&
                            !state.isMirrored;
                      }

                      final bool isSelf = _isThisDevice(sys, service);

                      return Positioned(
                        left: relLeft * areaWidth,
                        top: relTop * areaHeight,
                        width: relWidth * areaWidth - 4,
                        height: relHeight * areaHeight - 4,
                        child: _buildPositionedMonitor(
                          context,
                          system: sys,
                          isFocused: isFocused,
                          isSelf: isSelf,
                          onTap: () {
                            if (sys.isDirector) {
                              service.switchControlToLocal();
                            } else {
                              service.switchControlToClient(sys.host);
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                )
              else
                // Fallback: Wrap horizontal simple si no hay coordenadas
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _buildMonitorCard(
                      context,
                      system: director,
                      isFocused: state.isLocal && !state.isMirrored,
                      isSelf: false,
                      onTap: () => service.switchControlToLocal(),
                    ),
                    ...clients.map(
                      (client) => _buildMonitorCard(
                        context,
                        system: client,
                        isFocused: state.focusLocation.toLowerCase() ==
                                client.host.toLowerCase() &&
                            !state.isMirrored,
                        isSelf: _isThisDevice(client, service),
                        onTap: () =>
                            service.switchControlToClient(client.host),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 8),
              // Leyenda
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _legendDot(AppTheme.primary, 'Activo'),
                  const SizedBox(width: 16),
                  _legendDot(AppTheme.secondary, 'Este dispositivo'),
                  const SizedBox(width: 16),
                  _legendDot(Colors.white38, 'Otros'),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(
                fontSize: 10, color: Colors.white.withValues(alpha: 0.5))),
      ],
    );
  }

  /// Determina si un ClientSystem corresponde a este dispositivo Android.
  bool _isThisDevice(ClientSystem sys, InputDirectorService service) {
    if (sys.isDirector) return false;
    final clientName = service.clientName.toLowerCase();
    final host = sys.host.toLowerCase();
    // Comparar contra el nombre de cliente configurado O la IP conocida
    return host == clientName ||
        host == 'tablet-id' ||
        host == '10.0.0.16';
  }

  /// Monitor posicionado por coordenadas de cuadrícula (Stack layout).
  Widget _buildPositionedMonitor(
    BuildContext context, {
    required ClientSystem system,
    required bool isFocused,
    required bool isSelf,
    required VoidCallback onTap,
  }) {
    final isConnected = service.isConnected;
    final borderColor = isFocused
        ? AppTheme.primary
        : isSelf
            ? AppTheme.secondary
            : AppTheme.border;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: isConnected ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        margin: const EdgeInsets.all(2),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isFocused
              ? AppTheme.primary.withValues(alpha: 0.22)
              : isSelf
                  ? AppTheme.secondary.withValues(alpha: 0.12)
                  : AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: borderColor,
            width: isFocused ? 2 : 1,
          ),
          boxShadow: isFocused
              ? [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          mainAxisSize: MainAxisSize.max,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  system.isDirector
                      ? Icons.laptop_windows_rounded
                      : isSelf
                          ? Icons.phone_android_rounded
                          : Icons.desktop_windows_rounded,
                  size: 16,
                  color: isFocused
                      ? AppTheme.primaryAccent
                      : isSelf
                          ? AppTheme.secondary
                          : Colors.white60,
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: isFocused
                        ? AppTheme.primary
                        : isSelf
                            ? AppTheme.secondary.withValues(alpha: 0.3)
                            : AppTheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    isFocused
                        ? 'ACTIVO'
                        : isSelf
                            ? 'ANDROID'
                            : (system.isDirector ? 'DIR' : 'CLI'),
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      color: isFocused ? Colors.black : Colors.white70,
                    ),
                  ),
                ),
              ],
            ),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    system.host,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '[${system.left},${system.top}]→[${system.right},${system.bottom}]',
                    style: TextStyle(
                      fontSize: 9,
                      color: Colors.white.withValues(alpha: 0.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Monitor estilo tarjeta (fallback para Wrap layout).
  Widget _buildMonitorCard(
    BuildContext context, {
    required ClientSystem system,
    required bool isFocused,
    required bool isSelf,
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
              : isSelf
                  ? AppTheme.secondary.withValues(alpha: 0.12)
                  : AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isFocused
                ? AppTheme.primary
                : isSelf
                    ? AppTheme.secondary
                    : AppTheme.border,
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
                      : isSelf
                          ? Icons.phone_android_rounded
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
                        : isSelf
                            ? 'ANDROID'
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
                  'Coord: [${system.left}, ${system.top}] → [${system.right}, ${system.bottom}]',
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
