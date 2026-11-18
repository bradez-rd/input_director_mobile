import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../models/discovered_device.dart';
import '../../models/paired_device.dart';
import '../../services/input_director_service.dart';
import '../../services/native_udp_client.dart';
import '../../theme/app_theme.dart';
import '../widgets/system_monitor_grid.dart';

class SystemsTab extends StatefulWidget {
  final InputDirectorService service;
  final int initialTabIndex;

  const SystemsTab({
    super.key,
    required this.service,
    this.initialTabIndex = 0,
  });

  @override
  State<SystemsTab> createState() => SystemsTabState();
}

class SystemsTabState extends State<SystemsTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Controladores para conexión manual rápida
  late final TextEditingController _manualHostController;
  late final TextEditingController _manualPortController;
  late final TextEditingController _manualClientNameController;

  // Controladores para ajustes globales
  late final TextEditingController _defaultPortController;
  late final TextEditingController _defaultClientNameController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );

    _manualHostController =
        TextEditingController(text: widget.service.host.isNotEmpty ? widget.service.host : '');
    _manualPortController =
        TextEditingController(text: '${widget.service.port}');
    _manualClientNameController =
        TextEditingController(text: widget.service.clientName);

    _defaultPortController =
        TextEditingController(text: '${widget.service.port}');
    _defaultClientNameController =
        TextEditingController(text: widget.service.clientName);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _manualHostController.dispose();
    _manualPortController.dispose();
    _manualClientNameController.dispose();
    _defaultPortController.dispose();
    _defaultClientNameController.dispose();
    super.dispose();
  }

  void switchToSettings() {
    if (_tabController.index != 1) {
      _tabController.animateTo(1);
    }
  }

  void switchToDevices() {
    if (_tabController.index != 0) {
      _tabController.animateTo(0);
    }
  }

  void _openAddOrEditDeviceDialog([PairedDevice? device]) {
    final isEditing = device != null;
    final nameCtrl = TextEditingController(text: device?.name ?? '');
    final hostCtrl = TextEditingController(text: device?.host ?? '');
    final portCtrl = TextEditingController(
      text: '${device?.port ?? NativeUdpClient.defaultPort}',
    );
    final clientNameCtrl = TextEditingController(
      text: device?.clientName ?? widget.service.clientName,
    );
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
                    hintText: '10.0.0.9 o 192.168.1.100',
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
                          labelText: 'Puerto UDP (31234)',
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
                  title: const Text('Reconectar automáticamente',
                      style: TextStyle(fontSize: 13)),
                  subtitle: const Text('Intentar conectar al iniciar la app',
                      style: TextStyle(fontSize: 11, color: Colors.white54)),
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
              child: const Text('Cancelar',
                  style: TextStyle(color: Colors.white60)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
              onPressed: () {
                final host = hostCtrl.text.trim();
                if (host.isEmpty) return;
                final name = nameCtrl.text.trim().isNotEmpty
                    ? nameCtrl.text.trim()
                    : 'PC $host';
                final port = int.tryParse(portCtrl.text.trim()) ??
                    NativeUdpClient.defaultPort;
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
            child: const Text('Cancelar',
                style: TextStyle(color: Colors.white60)),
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

  void _connectManual() {
    final host = _manualHostController.text.trim();
    if (host.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, ingresa la dirección IP del equipo remoto.'),
          backgroundColor: AppTheme.warning,
        ),
      );
      return;
    }
    final port = int.tryParse(_manualPortController.text.trim()) ??
        NativeUdpClient.defaultPort;
    final clientName = _manualClientNameController.text.trim().isNotEmpty
        ? _manualClientNameController.text.trim()
        : widget.service.clientName;

    widget.service.connectNative(
      host,
      port: port,
      clientName: clientName,
      targetHostName: 'PC $host',
    );
  }

  void _resetDefaults() {
    _manualPortController.text = '31234';
    _manualClientNameController.text = 'TABLET-ID';
    _defaultPortController.text = '31234';
    _defaultClientNameController.text = 'TABLET-ID';

    widget.service.updateSettings(
      port: 31234,
      clientName: 'TABLET-ID',
      mouseSensitivity: 1.6,
      scrollSensitivity: 1.0,
      invertScroll: false,
      keepAliveSeconds: 2,
      autoReconnect: true,
    );

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Ajustes restablecidos a sus valores por defecto.'),
        backgroundColor: AppTheme.primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Selector superior unificado: Equipos & Red | Ajustes & Protocolo
        Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          decoration: BoxDecoration(
            color: const Color(0xFF161922),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.border),
          ),
          child: TabBar(
            controller: _tabController,
            indicator: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.primary.withValues(alpha: 0.6)),
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            labelColor: AppTheme.primary,
            unselectedLabelColor: Colors.white60,
            labelStyle:
                const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            dividerColor: Colors.transparent,
            tabs: const [
              Tab(
                icon: Icon(Icons.devices_rounded, size: 20),
                text: 'Equipos & Red',
                height: 48,
              ),
              Tab(
                icon: Icon(Icons.tune_rounded, size: 20),
                text: 'Ajustes & Protocolo',
                height: 48,
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildDevicesView(),
              _buildSettingsView(),
            ],
          ),
        ),
      ],
    );
  }

  /// =========================================================================
  /// PESTAÑA 1: EQUIPOS & RED (Gestión, Conexión, Descubrimiento y Monitores)
  /// =========================================================================
  Widget _buildDevicesView() {
    final service = widget.service;
    final isConnected = service.isConnected;
    final isMirrored = service.isMirrored;
    final pairedList = service.pairedDevices;
    final discoveredList = service.discoveredDevices;
    final activeSessions = service.activeSessions;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        // 1. Selector de Foco y Modo Espejo (Multidispositivo)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(
            color: isMirrored
                ? AppTheme.warning.withValues(alpha: 0.12)
                : (isConnected
                    ? AppTheme.primary.withValues(alpha: 0.08)
                    : const Color(0xFF161922)),
            customBorder: Border.all(
              color: isMirrored
                  ? AppTheme.warning
                  : (isConnected
                      ? AppTheme.primary.withValues(alpha: 0.5)
                      : AppTheme.border),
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
                            : (isConnected
                                ? Icons.devices_rounded
                                : Icons.link_off_rounded),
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
                                : service.state.statusMessage,
                            style: TextStyle(
                              fontSize: 11,
                              color: isMirrored
                                  ? AppTheme.warning
                                  : (isConnected
                                      ? AppTheme.success
                                      : Colors.white54),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isMirrored
                          ? AppTheme.warning
                          : AppTheme.surfaceVariant,
                      foregroundColor:
                          isMirrored ? Colors.black : Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      textStyle: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.bold),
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
                        fontWeight:
                            isFocused ? FontWeight.bold : FontWeight.normal,
                        fontSize: 12,
                      ),
                      onSelected: (_) =>
                          service.switchFocusToDevice(session.id),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 2. Conexión Manual Rápida (IP + Puerto UDP 31234)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: AppTheme.glassCard(color: const Color(0xFF141824)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.flash_on_rounded, size: 18, color: AppTheme.primaryAccent),
                  SizedBox(width: 8),
                  Text(
                    'Conexión Directa por IP',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _manualHostController,
                      decoration: const InputDecoration(
                        labelText: 'IP del PC',
                        hintText: '10.0.0.9',
                        isDense: true,
                        prefixIcon: Icon(Icons.dns_rounded, size: 18),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _manualPortController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Puerto',
                        hintText: '31234',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                    ),
                    onPressed: _connectManual,
                    child: const Text('Conectar',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // 3. Equipos Vinculados (Guardados en Almacenamiento Persistente)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Row(
              children: [
                Icon(Icons.bookmark_added_rounded,
                    size: 20, color: AppTheme.primary),
                SizedBox(width: 8),
                Text(
                  'Equipos Vinculados (Guardados)',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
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
        const SizedBox(height: 6),

        if (pairedList.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: AppTheme.glassCard(),
            child: Center(
              child: Column(
                children: [
                  const Icon(Icons.devices_other_rounded,
                      size: 38, color: Colors.white24),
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

        const SizedBox(height: 22),

        // 4. Descubrimiento Automático en la Red Local (LAN)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Row(
              children: [
                Icon(Icons.radar_rounded, size: 20, color: AppTheme.secondary),
                SizedBox(width: 8),
                Text(
                  'Descubrimiento Automático en LAN',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            IconButton(
              tooltip: 'Escanear red local ahora',
              icon: service.isScanning
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded),
              onPressed:
                  service.isScanning ? null : () => service.scanNetwork(),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Equipos compatibles detectados en tu red local (Puerto oficial 31234):',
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
                        : 'No se han detectado nuevos equipos en la red. Pulsa el botón de escanear o conecta por IP.',
                    style: const TextStyle(fontSize: 12, color: Colors.white60),
                  ),
                ),
              ],
            ),
          )
        else
          ...discoveredList
              .map((discovered) => _buildDiscoveredDeviceCard(discovered)),

        const SizedBox(height: 22),

        // 5. Distribución Visual de Monitores y Bordes
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Distribución de Monitores y Bordes',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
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
    final isConnected = service.activeSessions.any(
        (s) => s.address.address == device.host && s.isConnected);
    final sessionKey = '${device.host}:${device.port}';
    final isFocused =
        service.focusedSessionId == sessionKey && !service.isMirrored;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.glassCard(
        color: isFocused
            ? AppTheme.primary.withValues(alpha: 0.15)
            : (isConnected
                ? AppTheme.success.withValues(alpha: 0.08)
                : AppTheme.surface),
        customBorder: Border.all(
          color: isFocused
              ? AppTheme.primary
              : (isConnected
                  ? AppTheme.success.withValues(alpha: 0.4)
                  : AppTheme.border),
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
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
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
          if (isConnected) ...[
            if (!isFocused)
              IconButton(
                tooltip: 'Dar foco de control',
                icon: const Icon(Icons.touch_app_rounded,
                    color: AppTheme.primary),
                onPressed: () => service.switchFocusToDevice(sessionKey),
              ),
            IconButton(
              tooltip: 'Desconectar',
              icon: const Icon(Icons.link_off_rounded, color: AppTheme.danger),
              onPressed: () =>
                  service.disconnectFromDevice(device.host, port: device.port),
            ),
          ] else ...[
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.black,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                textStyle:
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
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
            icon: const Icon(Icons.more_vert_rounded,
                size: 20, color: Colors.white54),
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
                    Icon(Icons.delete_rounded,
                        size: 16, color: AppTheme.danger),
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
    final isPaired = service.pairedDevices
        .any((d) => d.host == discovered.host && d.port == discovered.port);
    final isConnected = service.activeSessions.any((s) =>
        s.address.address == discovered.host && s.isConnected);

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
            child: const Icon(Icons.wifi_tethering_rounded,
                color: AppTheme.secondary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  discovered.name,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white),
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
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.success.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text('Conectado',
                  style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.success,
                      fontWeight: FontWeight.bold)),
            )
          else
            ElevatedButton.icon(
              icon: const Icon(Icons.link_rounded, size: 14),
              label: Text(isPaired ? 'Conectar' : 'Vincular y Conectar'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.secondary,
                foregroundColor: Colors.black,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                textStyle:
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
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

  /// =========================================================================
  /// PESTAÑA 2: AJUSTES & PROTOCOLO (Trackpad, Receptor, UDP, Diagnóstico)
  /// =========================================================================
  Widget _buildSettingsView() {
    final service = widget.service;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (kIsWeb) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: AppTheme.glassCard(
              color: AppTheme.warning.withValues(alpha: 0.12),
            ),
            child: const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: AppTheme.warning),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Entorno web: los sockets UDP directos requieren ejecutar la app nativa en Android o Windows.',
                    style: TextStyle(color: AppTheme.warning, height: 1.3),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // 1. Control del Cursor y Touchpad
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.mouse_rounded, color: AppTheme.primary),
                  SizedBox(width: 10),
                  Text(
                    'Sensibilidad de Cursor y Rueda',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Sensibilidad del Trackpad',
                      style: TextStyle(fontSize: 13)),
                  Text(
                    '${service.mouseSensitivity.toStringAsFixed(1)}x',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                ],
              ),
              Slider(
                value: service.mouseSensitivity,
                min: 0.5,
                max: 4.0,
                divisions: 35,
                label: '${service.mouseSensitivity.toStringAsFixed(1)}x',
                onChanged: (val) =>
                    service.updateSettings(mouseSensitivity: val),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Velocidad de desplazamiento (Scroll)',
                      style: TextStyle(fontSize: 13)),
                  Text(
                    '${service.scrollSensitivity.toStringAsFixed(1)}x',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryAccent,
                    ),
                  ),
                ],
              ),
              Slider(
                value: service.scrollSensitivity,
                min: 0.5,
                max: 3.0,
                divisions: 25,
                activeColor: AppTheme.primaryAccent,
                label: '${service.scrollSensitivity.toStringAsFixed(1)}x',
                onChanged: (val) =>
                    service.updateSettings(scrollSensitivity: val),
              ),
              const Divider(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Invertir dirección del scroll',
                            style: TextStyle(fontSize: 13)),
                        Text(
                          'Desplazamiento natural (estilo pantalla táctil)',
                          style:
                              TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: service.invertScroll,
                    onChanged: (val) =>
                        service.updateSettings(invertScroll: val),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 2. Modo Receptor (Permitir que el PC controle Android)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(
            color: service.receiverMode
                ? AppTheme.warning.withValues(alpha: 0.08)
                : const Color(0xFF161922),
          ),
          child: Row(
            children: [
              Icon(
                Icons.phonelink_lock_rounded,
                color: service.receiverMode
                    ? AppTheme.warning
                    : Colors.white54,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Permitir control del PC hacia Android',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Desactivado por seguridad. Actívalo si deseas que el cursor del PC pueda pasar hacia la pantalla de esta tablet.',
                      style: TextStyle(fontSize: 11, color: Colors.white60),
                    ),
                  ],
                ),
              ),
              Switch(
                value: service.receiverMode,
                onChanged: kIsWeb
                    ? null
                    : (enabled) async {
                        await service.setReceiverMode(enabled);
                      },
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 3. Protocolo UDP y Opciones de Red
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.network_ping_rounded, color: AppTheme.secondary),
                  SizedBox(width: 10),
                  Text(
                    'Protocolo & Heartbeat UDP',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _defaultClientNameController,
                      decoration: const InputDecoration(
                        labelText: 'Nombre autorizado global',
                        hintText: 'TABLET-ID',
                        prefixIcon: Icon(Icons.badge_rounded),
                      ),
                      onChanged: (val) {
                        service.updateSettings(
                          clientName:
                              val.trim().isEmpty ? 'TABLET-ID' : val.trim(),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _defaultPortController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Puerto normal',
                        hintText: '31234',
                        prefixIcon: Icon(Icons.numbers_rounded),
                      ),
                      onChanged: (val) {
                        final port = int.tryParse(val.trim()) ??
                            NativeUdpClient.defaultPort;
                        service.updateSettings(port: port);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Frecuencia de Keep-Alive / Ping',
                            style: TextStyle(fontSize: 13)),
                        Text(
                          'Pings periódicos Tipo 42 y anuncios Tipo 20',
                          style:
                              TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                  DropdownButton<int>(
                    value: service.keepAliveSeconds,
                    dropdownColor: const Color(0xFF1E2230),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('1 segundo')),
                      DropdownMenuItem(value: 2, child: Text('2 segundos')),
                      DropdownMenuItem(value: 5, child: Text('5 segundos')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        service.updateSettings(keepAliveSeconds: val);
                      }
                    },
                  ),
                ],
              ),
              const Divider(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Reconexión automática',
                            style: TextStyle(fontSize: 13)),
                        Text(
                          'Reconectar si se interrumpe el enlace UDP',
                          style:
                              TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: service.autoReconnect,
                    onChanged: (val) =>
                        service.updateSettings(autoReconnect: val),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 4. Herramientas, Restablecimiento & Diagnóstico
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.build_circle_outlined, color: Colors.white70),
                  SizedBox(width: 10),
                  Text(
                    'Herramientas & Diagnóstico',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.radar_rounded),
                      label: Text(service.isScanning
                          ? 'Escaneando...'
                          : 'Escanear Red LAN'),
                      onPressed: kIsWeb || service.isScanning
                          ? null
                          : () async {
                              await service.scanNetwork();
                              if (context.mounted) {
                                final count =
                                    service.discoveredDevices.length;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      count == 0
                                          ? 'Escaneo completado. No se encontraron nuevos equipos en la red local.'
                                          : 'Escaneo completado: $count equipo(s) detectado(s).',
                                    ),
                                    backgroundColor: count > 0
                                        ? AppTheme.success
                                        : AppTheme.primary,
                                  ),
                                );
                              }
                            },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.restart_alt_rounded),
                      label: const Text('Valores defecto'),
                      onPressed: _resetDefaults,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline_rounded,
                        size: 16, color: Colors.white54),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Protocolo Input Director: Header 140B (0x8C), Tipo 5 Autorización, Tipo 42/43 Ping/Pong, Tipo 11 Entrada. Licencia: Personal Non-Commercial (0). Puerto normal: 31234.',
                        style: TextStyle(fontSize: 10, color: Colors.white54),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
