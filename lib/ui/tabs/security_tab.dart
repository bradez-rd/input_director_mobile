import 'package:flutter/material.dart';

import '../../services/input_director_service.dart';
import '../../theme/app_theme.dart';

class SecurityTab extends StatelessWidget {
  final InputDirectorService service;

  const SecurityTab({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    final state = service.state;
    final currentProfile = service.profiles.isNotEmpty ? service.profiles.first : null;

    final authorizedComputers = [
      'Este dispositivo (Cliente Android)',
      if (currentProfile != null) ...currentProfile.clients.map((c) => '${c.host} (Puerto: ${c.port})'),
      if (state.hostName.isNotEmpty) '${state.hostName} (Director)',
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Tarjeta de Información del Sistema Host
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.info_outline_rounded,
                        color: AppTheme.primary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Información de Input Director',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildInfoRow('Equipo Director:',
                  state.hostName.isNotEmpty ? state.hostName : 'Detectando en red local...'),
              _buildInfoRow('VersiÃ³n de Input Director:', 'v2.4.0 (x64)'),
              _buildInfoRow('Puerto de Red Predeterminado:', '31234 (UDP / TCP)'),
              _buildInfoRow('Estado del Servicio:',
                  state.isEnabled ? 'Habilitado (Activo)' : 'Deshabilitado'),
              _buildInfoRow('Mecanismo de IntegraciÃ³n:',
                  'IDCmd.exe + Named Pipe (EndPointIntegrationv1)'),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Seguridad y Control de Acceso (Slave / Client)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.shield_rounded, color: AppTheme.success),
                      SizedBox(width: 10),
                      Text(
                        'Control de Acceso y Seguridad',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.success.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.success),
                    ),
                    child: const Text(
                      'AUTORIZADO',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.success,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Equipos y direcciones IP autorizadas en Input Director:',
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
              const SizedBox(height: 8),
              ...authorizedComputers.map(
                (comp) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_outline_rounded,
                          size: 15, color: AppTheme.success),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          comp,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(color: AppTheme.border, height: 20),
              _buildSecurityCheck(
                'Allow Integration Extensions (Extensiones de IntegraciÃ³n)',
                'Requerido por IDCmd.exe para control remoto y consultas.',
                true,
              ),
              _buildSecurityCheck(
                'Solo Administradores Locales pueden cambiar configuraciÃ³n',
                'Protege contra modificaciones no autorizadas en Windows.',
                false,
              ),
              _buildSecurityCheck(
                'Sincronizar Bloqueo de SesiÃ³n con el Director',
                'Bloquea los clientes automÃ¡ticamente al bloquear el Director.',
                false,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Preferencias Globales (GlobalPrefs)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.tune_rounded, color: AppTheme.secondary),
                  SizedBox(width: 10),
                  Text(
                    'Preferencias Globales de Input Director',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildPrefRow(
                'Portapapeles Compartido (Shared Clipboard)',
                'Activo (Modo transferencia UseIDFileCopy)',
                Icons.content_paste_rounded,
              ),
              _buildPrefRow(
                'Efecto Onda de Agua en el Cursor (Water Ripple)',
                'Activo (ayuda a localizar el cursor en pantallas remotas)',
                Icons.waves_rounded,
              ),
              _buildPrefRow(
                'Ocultar Puntero en Pantallas Remotas',
                'Activo',
                Icons.visibility_off_rounded,
              ),
              _buildPrefRow(
                'Iniciar AutomÃ¡ticamente con Windows',
                'Activo (Startup State: Enabled)',
                Icons.power_settings_new_rounded,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 12, color: Colors.white60)),
          Text(value,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white)),
        ],
      ),
    );
  }

  Widget _buildSecurityCheck(String title, String desc, bool enabled) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            enabled ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
            size: 18,
            color: enabled ? AppTheme.primaryAccent : Colors.white38,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white),
                ),
                Text(
                  desc,
                  style: TextStyle(
                      fontSize: 10, color: Colors.white.withValues(alpha: 0.5)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrefRow(String title, String status, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppTheme.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white)),
                Text(status,
                    style: TextStyle(
                        fontSize: 10,
                        color: Colors.white.withValues(alpha: 0.5))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
