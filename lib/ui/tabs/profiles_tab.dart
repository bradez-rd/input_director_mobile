import 'package:flutter/material.dart';

import '../../models/director_profile.dart';
import '../../services/input_director_service.dart';
import '../../theme/app_theme.dart';

class ProfilesTab extends StatelessWidget {
  final InputDirectorService service;

  const ProfilesTab({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    final state = service.state;
    final isConnected = service.isConnected;
    final profiles = service.profiles;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Tarjeta de Transiciones de Borde de Pantalla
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
                      Icon(Icons.swap_horiz_rounded, color: AppTheme.primary),
                      SizedBox(width: 10),
                      Text(
                        'Transiciones en el Borde de Pantalla',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.success.withValues(alpha: 0.2),
                          foregroundColor: AppTheme.success,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: isConnected
                            ? () => service.toggleTransitions(true)
                            : null,
                        child: const Text('Activar'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.danger.withValues(alpha: 0.2),
                          foregroundColor: AppTheme.danger,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: isConnected
                            ? () => service.toggleTransitions(false)
                            : null,
                        child: const Text('Desactivar'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Permite que el puntero salte automÃ¡ticamente al monitor contiguo al empujar contra el borde fÃ­sico de la pantalla.',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Listado de Perfiles de ConfiguraciÃ³n
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Perfiles de DisposiciÃ³n de Pantallas',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.sync_rounded, size: 20),
              onPressed: isConnected ? () => service.refreshProfiles() : null,
            ),
          ],
        ),
        const SizedBox(height: 8),

        ...profiles.map(
          (profile) => _buildProfileCard(
            context,
            profile: profile,
            isActive: state.activeProfile.toLowerCase() ==
                profile.name.toLowerCase(),
            onSelect: () => service.switchToProfile(profile.name),
          ),
        ),
        const SizedBox(height: 16),

        // Atajos de retorno configurados en Input Director
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.keyboard_command_key_rounded,
                      color: AppTheme.secondary),
                  SizedBox(width: 10),
                  Text(
                    'Atajos de Retorno y Emergencia',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildShortcutRow(
                'Retorno al Director',
                'LeftCtrl + LeftAlt + CtrlBrk',
                () => service.switchControlToLocal(),
              ),
              const Divider(color: AppTheme.border, height: 16),
              _buildShortcutRow(
                'Bloquear Pantalla Remota',
                'LeftCtrl + LeftWin + L',
                () => service.sendShortcut([0x11, 0x5b], 0x4c),
              ),
              const Divider(color: AppTheme.border, height: 16),
              _buildShortcutRow(
                'Alternar Modo Espejo',
                'LeftCtrl + LeftWin + M',
                () => service.switchToMirrorMode(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProfileCard(
    BuildContext context, {
    required DirectorProfile profile,
    required bool isActive,
    required VoidCallback onSelect,
  }) {
    final isConnected = service.isConnected;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.glassCard(
        color: isActive
            ? AppTheme.primary.withValues(alpha: 0.12)
            : AppTheme.surface,
        customBorder: Border.all(
          color: isActive ? AppTheme.primary : AppTheme.border,
          width: isActive ? 1.5 : 1,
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
                    Icons.layers_rounded,
                    color: isActive ? AppTheme.primaryAccent : Colors.white60,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    profile.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              if (isActive)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'PERFIL ACTIVO',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.black,
                    ),
                  ),
                )
              else
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.surfaceVariant,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isConnected ? onSelect : null,
                  child: const Text('Activar Perfil'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Monitores incluidos: Director (Local) + ${profile.clients.length} cliente(s)',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                profile.cursorWrapAround
                    ? Icons.check_circle_rounded
                    : Icons.cancel_rounded,
                size: 14,
                color: profile.cursorWrapAround
                    ? AppTheme.success
                    : Colors.white38,
              ),
              const SizedBox(width: 6),
              Text(
                'Envoltura de cursor (Wrap Around): ${profile.cursorWrapAround ? 'SÃ­' : 'No'}',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildShortcutRow(String title, String keys, VoidCallback onTrigger) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            Text(
              keys,
              style: const TextStyle(
                fontSize: 11,
                fontFamily: 'monospace',
                color: AppTheme.primaryAccent,
              ),
            ),
          ],
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.surfaceVariant,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          ),
          onPressed: service.isConnected ? onTrigger : null,
          child: const Text('Ejecutar', style: TextStyle(fontSize: 11)),
        ),
      ],
    );
  }
}
