import 'package:flutter/material.dart';

import '../../models/discovered_device.dart';
import '../../models/paired_device.dart';
import '../../services/input_director_service.dart';
import '../../services/native_udp_client.dart';
import '../../theme/app_theme.dart';
import '../widgets/system_monitor_grid.dart';

class SystemsTab extends StatefulWidget {
  final InputDirectorService service;

  const SystemsTab({super.key, required this.service});

  @override
  State<SystemsTab> createState() => _SystemsTabState();
}

class _SystemsTabState extends State<SystemsTab> {
  void _openAddOrEditDeviceDialog([PairedDevice? device]) {
    final isEditing = device != null;
    final nameCtrl = TextEditingController(text: device?.name ?? '');
    final hostCtrl = TextEditingController(text: device?.host ?? '');
    final portCtrl = TextEditingController(text: '${device?.port ?? NativeUdpClient.defaultPort}');
    final clientNameCtrl = TextEditingController(text: device?.clientName ?? widget.service.clientName);
    bool autoConnect = device?.autoConnect ?? true;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1B202E),
          title: Text(
            isEditing ? 'Editar Equipo Vinculado' : 'Vincular Nuevo Equipo',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre / Alias del Equipo',
                    hintText: 'PC Escritorio, Laptop...',
                    prefixIcon: Icon(Icons.computer_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: hostCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Dirección IP o Hostname',
                    hintText: '192.168.1.100',
                    prefixIcon: Icon(Icons.dns_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: portCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Puerto UDP',
                          hintText: '31234',
                          prefixIcon: Icon(Icons.numbers_rounded),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: clientNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nombre Autorizado',
                          hintText: 'TABLET-ID',
                          prefixIcon: Icon(Icons.badge_rounded),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  title: const Text('Reconectar automáticamente', style: TextStyle(fontSize: 13)),
                  subtitle: const Text('Intentar conectar al iniciar la app', style: TextStyle(fontSize: 11, color: Colors.white54)),
                  value: autoConnect,
                  onChanged: (val) => setDialogState(() => autoConnect = val),
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar', style: TextStyle(color: Colors.white60)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
              onPressed: () {
                final host = hostCtrl.text.trim();
                if (host.isEmpty) return;
                final name = nameCtrl.text.trim().isNotEmpty
                    ? nameCtrl.text.trim()
                    : 'PC $host';
                final port = int.tryParse(portCtrl.text.trim()) ?? NativeUdpClient.defaultPort;
                final clientName = clientNameCtrl.text.trim().isNotEmpty
                    ? clientNameCtrl.text.trim()
                    : widget.service.clientName;

                final newDevice = PairedDevice(
                  id: device?.id ?? 'dev_${host}_$port',
                  name: name,
                  host: host,
                  port: port,
                  clientName: clientName,
                  autoConnect: autoConnect,
                  lastConnected: device?.lastConnected ?? DateTime.now(),
                );

                if (isEditing) {
                  widget.service.updatePairedDevice(newDevice);
                } else {
                  widget.service.addPairedDevice(newDevice);
                }
                Navigator.pop(ctx);
              },
              child: Text(isEditing ? 'Guardar Cambios' : 'Vincular'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteDevice(PairedDevice device) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1B202E),
        title: const Text('Eliminar Equipo'),
        content: Text('¿Deseas desvincular "${device.name}" (${device.host})?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () {
              widget.service.deletePairedDevice(device.id);
              Navigator.pop(ctx);
            },
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final isConnected = service.isConnected;
    final isMirrored = service.isMirrored;
    final pairedList = service.pairedDevices;
    final discoveredList = service.discoveredDevices;
    final activeSessions = service.activeSessions;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. Selector de Foco y Modo Espejo (Multidispositivo)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(
            color: isMirrored
                ? AppTheme.warning.withValues(alpha: 0.12)
                : (isConnected ? AppTheme.primary.withValues(alpha: 0.08) : const Color(0xFF161922)),
            customBorder: Border.all(
              color: isMirrored
                  ? AppTheme.warning
                  : (isConnected ? AppTheme.primary.withValues(alpha: 0.5) : AppTheme.border),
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
                        isMirrored
                            ? Icons.copy_rounded
                            : (isConnected ? Icons.devices_rounded : Icons.link_off_rounded),
                        color: isMirrored
                            ? AppTheme.warning
                            : (isConnected ? AppTheme.primary : Colors.white38),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMirrored
                                ? 'Modo Espejo Activo (Todos los Equipos)'
                                : 'Foco: ${service.currentFocusDisplayName}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            isConnected
                                ? '${service.connectedDevicesCount} equipo(s) conectado(s) en simultáneo'
                                : 'Sin conexión activa',
                            style: TextStyle(
                              fontSize: 11,
                              color: isMirrored
                                  ? AppTheme.warning
                                  : (isConnected ? AppTheme.success : Colors.white54),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isMirrored ? AppTheme.warning : AppTheme.surfaceVariant,
                      foregroundColor: isMirrored ? Colors.black : Colors.white,
                    ),
                    onPressed: isConnected
                        ? () => service.setMirrorMode(!isMirrored)
                        : null,
                    child: Text(isMirrored ? 'Detener Espejo' : 'Modo Espejo'),
                  ),
                ],
              ),
              if (activeSessions.length > 1 && !isMirrored) ...[
                const SizedBox(height: 12),
                const Text(
                  'Cambiar foco activo de control:',
                  style: TextStyle(fontSize: 11, color: Colors.white60),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: activeSessions.map((session) {
                    final isFocused = service.focusedSessionId == session.id;
                    return ChoiceChip(
                      label: Text(session.displayName),
                      selected: isFocused,
                      selectedColor: AppTheme.primary,
                      labelStyle: TextStyle(
                        color: isFocused ? Colors.black : Colors.white,
                        fontWeight: isFocused ? FontWeight.bold : FontWeight.normal,
                        fontSize: 12,
                      ),
                      onSelected: (_) => service.switchFocusToDevice(session.id),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 18),

        // 2. Sección: Equipos Vinculados (Guardados)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Row(
              children: [
                Icon(Icons.bookmark_added_rounded, size: 20, color: AppTheme.primary),
                SizedBox(width: 8),
                Text(
                  'Equipos Vinculados (Guardados)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ],
            ),
            TextButton.icon(
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Vincular'),
              onPressed: () => _openAddOrEditDeviceDialog(),
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (pairedList.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: AppTheme.glassCard(),
            child: Center(
              child: Column(
                children: [
                  const Icon(Icons.devices_other_rounded, size: 40, color: Colors.white24),
                  const SizedBox(height: 8),
                  const Text(
                    'No hay equipos vinculados en el almacenamiento.',
                    style: TextStyle(color: Colors.white60, fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Vincular Primer Equipo'),
                    onPressed: () => _openAddOrEditDeviceDialog(),
                  ),
                ],
              ),
            ),
          )
        else
          ...pairedList.map((device) => _buildPairedDeviceCard(device)),

        const SizedBox(height: 24),

        // 3. Sección: Descubrimiento Automático en la Red Local (LAN)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Row(
              children: [
                Icon(Icons.radar_rounded, size: 20, color: AppTheme.secondary),
                SizedBox(width: 8),
                Text(
                  'Descubrimiento Automático en LAN',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ],
            ),
            IconButton(
              tooltip: 'Escanear red ahora',
              icon: service.isScanning
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded),
              onPressed: service.isScanning ? null : () => service.scanNetwork(),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Equipos compatibles detectados en tu red local (Tipo 40 / 41 UDP):',
          style: TextStyle(fontSize: 11, color: Colors.white54),
        ),
        const SizedBox(height: 8),

        if (discoveredList.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: AppTheme.glassCard(),
            child: Row(
              children: [
                service.isScanning
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.search_rounded, color: Colors.white38),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    service.isScanning
                        ? 'Buscando equipos compatibles en la red...'
                        : 'No se han detectado nuevos equipos en la red. Pulsa el botón de escanear o agrega la IP manualmente.',
                    style: const TextStyle(fontSize: 12, color: Colors.white60),
                  ),
                ),
              ],
            ),
          )
        else
          ...discoveredList.map((discovered) => _buildDiscoveredDeviceCard(discovered)),

        const SizedBox(height: 24),

        // 4. Distribución Visual de Monitores
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Distribución de Monitores y Bordes',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white),
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded, size: 20),
              onPressed: () => service.refreshProfiles(),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SystemMonitorGrid(service: service),
      ],
    );
  }

  Widget _buildPairedDeviceCard(PairedDevice device) {
    final service = widget.service;
    final isConnected = service.activeSessions.any((s) => s.address.address == device.host && s.isConnected);
    final sessionKey = '${device.host}:${device.port}';
    final isFocused = service.focusedSessionId == sessionKey && !service.isMirrored;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.glassCard(
        color: isFocused
            ? AppTheme.primary.withValues(alpha: 0.15)
            : (isConnected ? AppTheme.success.withValues(alpha: 0.08) : AppTheme.surface),
        customBorder: Border.all(
          color: isFocused
              ? AppTheme.primary
              : (isConnected ? AppTheme.success.withValues(alpha: 0.4) : AppTheme.border),
          width: isFocused ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isConnected
                  ? AppTheme.success.withValues(alpha: 0.2)
                  : AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.desktop_windows_rounded,
              color: isConnected ? AppTheme.success : Colors.white54,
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
                    Flexible(
                      child: Text(
                        device.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: isConnected ? AppTheme.success : Colors.white12,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isConnected
                            ? (isFocused ? 'CON FOCO' : 'CONECTADO')
                            : (device.isOnline ? 'EN LÍNEA' : 'GUARDADO'),
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: isConnected ? Colors.black : Colors.white70,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${device.host}:${device.port} · Cliente: ${device.clientName}',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          // Botón de acción rápida: Conectar / Controlar / Desconectar
          if (isConnected) ...[
            if (!isFocused)
              IconButton(
                tooltip: 'Dar foco de control',
                icon: const Icon(Icons.touch_app_rounded, color: AppTheme.primary),
                onPressed: () => service.switchFocusToDevice(sessionKey),
              ),
            IconButton(
              tooltip: 'Desconectar',
              icon: const Icon(Icons.link_off_rounded, color: AppTheme.danger),
              onPressed: () => service.disconnectFromDevice(device.host, port: device.port),
            ),
          ] else ...[
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
              ),
              onPressed: () => service.connectNative(
                device.host,
                port: device.port,
                clientName: device.clientName,
                targetHostName: device.name,
              ),
              child: const Text('Conectar'),
            ),
          ],
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, size: 20, color: Colors.white54),
            color: const Color(0xFF1E2230),
            onSelected: (val) {
              if (val == 'edit') {
                _openAddOrEditDeviceDialog(device);
              } else if (val == 'delete') {
                _confirmDeleteDevice(device);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_rounded, size: 16, color: Colors.white70),
                    SizedBox(width: 8),
                    Text('Editar'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_rounded, size: 16, color: AppTheme.danger),
                    SizedBox(width: 8),
                    Text('Eliminar', style: TextStyle(color: AppTheme.danger)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDiscoveredDeviceCard(DiscoveredDevice discovered) {
    final service = widget.service;
    final isPaired = service.pairedDevices.any((d) => d.host == discovered.host);
    final isConnected = service.activeSessions.any((s) => s.address.address == discovered.host && s.isConnected);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: AppTheme.glassCard(
        color: const Color(0xFF141924),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.secondary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.wifi_tethering_rounded, color: AppTheme.secondary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  discovered.name,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
                ),
                Text(
                  '${discovered.host}:${discovered.port} · En red local',
                  style: const TextStyle(fontSize: 11, color: Colors.white54),
                ),
              ],
            ),
          ),
          if (isConnected)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.success.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text('Conectado', style: TextStyle(fontSize: 11, color: AppTheme.success, fontWeight: FontWeight.bold)),
            )
          else
            ElevatedButton.icon(
              icon: const Icon(Icons.link_rounded, size: 14),
              label: Text(isPaired ? 'Conectar' : 'Vincular y Conectar'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.secondary,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
              ),
              onPressed: () => service.connectNative(
                discovered.host,
                port: discovered.port,
                targetHostName: discovered.name,
              ),
            ),
        ],
      ),
    );
  }
}
