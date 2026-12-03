import 'package:flutter/material.dart';

import '../../models/connection_mode.dart';
import '../../services/input_director_service.dart';
import '../../theme/app_theme.dart';

class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  final InputDirectorService service;
  final VoidCallback onOpenNetworkSettings;
  final VoidCallback? onOpenLogs;

  const AppHeader({
    super.key,
    required this.service,
    required this.onOpenNetworkSettings,
    this.onOpenLogs,
  });

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) {
    final connected = service.isConnected;
    final color = switch (service.linkState) {
      LinkState.connected => AppTheme.success,
      LinkState.connecting || LinkState.discovering => AppTheme.warning,
      LinkState.error => AppTheme.danger,
      LinkState.disconnected => Colors.white38,
    };
    return AppBar(
      titleSpacing: 16,
      title: Row(children: [
        const Icon(Icons.computer_rounded, color: AppTheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                service.state.hostName.isEmpty
                    ? 'Input Director'
                    : service.state.hostName,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            Text(connected ? 'UDP nativo · 31234' : service.state.statusMessage,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: color)),
          ]),
        ),
      ]),
      actions: [
        if (!connected)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary.withValues(alpha: 0.18),
                foregroundColor: AppTheme.primary,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text(
                'Reintentar',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              onPressed: () => service.retryConnection(),
            ),
          ),
        if (onOpenLogs != null)
          IconButton(
            tooltip: 'Ver Logs',
            icon: const Icon(Icons.terminal_rounded, size: 20),
            onPressed: onOpenLogs,
          ),
        Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        IconButton(
            tooltip: 'Configuración',
            icon: const Icon(Icons.tune_rounded),
            onPressed: onOpenNetworkSettings),
      ],
    );
  }
}
