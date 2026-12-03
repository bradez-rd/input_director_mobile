import 'package:flutter/material.dart';

import '../../services/input_director_service.dart';
import '../../theme/app_theme.dart';

class QuickActionBar extends StatelessWidget {
  final InputDirectorService service;

  const QuickActionBar({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    final isConnected = service.isConnected;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          if (!isConnected) ...[
            ActionChip(
              avatar: const Icon(Icons.refresh_rounded,
                  size: 16, color: AppTheme.primary),
              label: const Text('Reintentar conexión',
                  style: TextStyle(
                      color: AppTheme.primary, fontWeight: FontWeight.bold)),
              backgroundColor: AppTheme.primary.withValues(alpha: 0.15),
              side: const BorderSide(color: AppTheme.primary),
              onPressed: () => service.retryConnection(),
            ),
            const SizedBox(width: 8),
          ],
          // Bloquear Pantalla (Win + L)
          ActionChip(
            avatar: const Icon(Icons.lock_rounded, size: 16),
            label: const Text('Win + L'),
            backgroundColor: AppTheme.surfaceVariant,
            side: const BorderSide(color: AppTheme.border),
            onPressed: isConnected
                ? () => service.sendShortcut([0x5b], 0x4c) // VK_LWIN + 'L'
                : null,
          ),
          const SizedBox(width: 8),

          // Ctrl + Alt + Del
          ActionChip(
            avatar: const Icon(Icons.security_rounded, size: 16),
            label: const Text('Ctrl+Alt+Del'),
            backgroundColor: AppTheme.surfaceVariant,
            side: const BorderSide(color: AppTheme.border),
            onPressed: isConnected
                ? () => service.sendShortcut([0x11, 0x12], 0x2d) // Insert
                : null,
          ),
          const SizedBox(width: 8),

          // Mostrar Escritorio (Win + D)
          ActionChip(
            avatar: const Icon(Icons.desktop_windows_rounded, size: 16),
            label: const Text('Win + D'),
            backgroundColor: AppTheme.surfaceVariant,
            side: const BorderSide(color: AppTheme.border),
            onPressed: isConnected
                ? () => service.sendShortcut([0x5b], 0x44) // VK_LWIN + 'D'
                : null,
          ),
          const SizedBox(width: 8),

          // Administrador de Tareas (Ctrl + Shift + Esc)
          ActionChip(
            avatar: const Icon(Icons.speed_rounded, size: 16),
            label: const Text('Admin Tareas'),
            backgroundColor: AppTheme.surfaceVariant,
            side: const BorderSide(color: AppTheme.border),
            onPressed: isConnected
                ? () => service.sendShortcut([0x11, 0x10], 0x1b) // Esc
                : null,
          ),
          const SizedBox(width: 8),

          // Tecla Esc
          ActionChip(
            label: const Text('Esc'),
            backgroundColor: AppTheme.surfaceVariant,
            side: const BorderSide(color: AppTheme.border),
            onPressed: isConnected ? () => service.keyTap(0x1b) : null,
          ),
          const SizedBox(width: 8),

          // Tecla Tab
          ActionChip(
            label: const Text('Tab'),
            backgroundColor: AppTheme.surfaceVariant,
            side: const BorderSide(color: AppTheme.border),
            onPressed: isConnected ? () => service.keyTap(0x09) : null,
          ),
          const SizedBox(width: 8),

          // Tecla Enter
          ActionChip(
            label: const Text('Enter'),
            backgroundColor: AppTheme.surfaceVariant,
            side: const BorderSide(color: AppTheme.border),
            onPressed: isConnected ? () => service.keyTap(0x0d) : null,
          ),
        ],
      ),
    );
  }
}
