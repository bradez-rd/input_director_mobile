import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../services/input_director_service.dart';
import '../../services/native_udp_client.dart';
import '../../theme/app_theme.dart';

class ConfigTab extends StatefulWidget {
  final InputDirectorService service;

  const ConfigTab({super.key, required this.service});

  @override
  State<ConfigTab> createState() => _ConfigTabState();
}

class _ConfigTabState extends State<ConfigTab> {
  late final TextEditingController _hostController;
  late final TextEditingController _portController;
  late final TextEditingController _clientNameController;
  late final TextEditingController _targetHostController;

  @override
  void initState() {
    super.initState();
    _hostController = TextEditingController(text: widget.service.host);
    _portController = TextEditingController(text: '${widget.service.port}');
    _clientNameController =
        TextEditingController(text: widget.service.clientName);
    _targetHostController =
        TextEditingController(text: widget.service.targetHostName);
  }

  @override
  void dispose() {
    _hostController.dispose();
    _portController.dispose();
    _clientNameController.dispose();
    _targetHostController.dispose();
    super.dispose();
  }

  void _saveSettings() {
    final port = int.tryParse(_portController.text.trim()) ??
        NativeUdpClient.defaultPort;
    widget.service.updateSettings(
      host: _hostController.text.trim(),
      port: port,
      clientName: _clientNameController.text.trim().isEmpty
          ? 'TABLET-ID'
          : _clientNameController.text.trim(),
      targetHostName: _targetHostController.text.trim(),
    );
  }

  void _connectOrDisconnect() {
    if (widget.service.isConnected) {
      widget.service.disconnect();
    } else {
      _saveSettings();
      final host = _hostController.text.trim();
      if (host.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ingresa la dirección IP del PC Director.'),
            backgroundColor: AppTheme.warning,
          ),
        );
        return;
      }
      widget.service.connectNative(
        host,
        port: int.tryParse(_portController.text.trim()) ??
            NativeUdpClient.defaultPort,
        clientName: _clientNameController.text.trim().isEmpty
            ? 'TABLET-ID'
            : _clientNameController.text.trim(),
      );
    }
  }

  void _resetDefaults() {
    _portController.text = '31234';
    _clientNameController.text = 'TABLET-ID';
    _targetHostController.text = '';
    widget.service.updateSettings(
      port: 31234,
      clientName: 'TABLET-ID',
      targetHostName: '',
      mouseSensitivity: 1.6,
      scrollSensitivity: 1.0,
      invertScroll: false,
      keepAliveSeconds: 2,
      autoReconnect: true,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Valores de configuración restablecidos por defecto.'),
        backgroundColor: AppTheme.primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final connected = widget.service.isConnected;
    final state = widget.service.state;

    return ListView(
      padding: const EdgeInsets.all(16),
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

        // 1. Tarjeta de Estado y Conexión Principal
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(
            color: connected
                ? AppTheme.success.withValues(alpha: 0.08)
                : const Color(0xFF161922),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    connected
                        ? Icons.cloud_done_rounded
                        : Icons.cloud_off_rounded,
                    color: connected ? AppTheme.success : Colors.white38,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          connected
                              ? 'Conectado a ${state.hostName}'
                              : 'Desconectado',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          state.statusMessage,
                          style: TextStyle(
                            fontSize: 12,
                            color:
                                connected ? AppTheme.success : Colors.white60,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _hostController,
                enabled: !connected,
                onChanged: (_) => _saveSettings(),
                decoration: const InputDecoration(
                  labelText: 'IP o nombre del PC Director',
                  hintText: '192.168.1.50',
                  prefixIcon: Icon(Icons.dns_rounded),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _portController,
                      enabled: !connected,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _saveSettings(),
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
                      controller: _clientNameController,
                      enabled: !connected,
                      onChanged: (_) => _saveSettings(),
                      decoration: const InputDecoration(
                        labelText: 'Nombre autorizado',
                        hintText: 'TABLET-ID',
                        prefixIcon: Icon(Icons.badge_rounded),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _targetHostController,
                enabled: !connected,
                onChanged: (_) => _saveSettings(),
                decoration: const InputDecoration(
                  labelText: 'Nombre del Director (Opcional)',
                  hintText: 'WIN-DIRECTOR',
                  prefixIcon: Icon(Icons.computer_rounded),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        connected ? AppTheme.danger : AppTheme.primary,
                  ),
                  icon: Icon(
                    connected ? Icons.link_off_rounded : Icons.power_rounded,
                  ),
                  label: Text(
                    connected
                        ? 'Desconectar de Input Director'
                        : 'Conectar por UDP',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onPressed: kIsWeb ? null : _connectOrDisconnect,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // El receptor está desactivado por defecto: anunciar la tablet sin
        // quererla permite que Input Director transfiera el foco al cruzar un
        // borde del monitor del Director.
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(
            color: widget.service.receiverMode
                ? AppTheme.warning.withValues(alpha: 0.08)
                : const Color(0xFF161922),
          ),
          child: Row(
            children: [
              Icon(
                Icons.phonelink_lock_rounded,
                color: widget.service.receiverMode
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
                      'Desactivado por seguridad. Actívalo solo si deseas que el cursor y teclado del Director pasen a esta tablet.',
                      style: TextStyle(fontSize: 11, color: Colors.white60),
                    ),
                  ],
                ),
              ),
              Switch(
                value: widget.service.receiverMode,
                onChanged: kIsWeb
                    ? null
                    : (enabled) async {
                        _saveSettings();
                        await widget.service.setReceiverMode(enabled);
                      },
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // 2. Control de Ratón y Touchpad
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
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
                    '${widget.service.mouseSensitivity.toStringAsFixed(1)}x',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                ],
              ),
              Slider(
                value: widget.service.mouseSensitivity,
                min: 0.5,
                max: 4.0,
                divisions: 35,
                label: '${widget.service.mouseSensitivity.toStringAsFixed(1)}x',
                onChanged: (val) =>
                    widget.service.updateSettings(mouseSensitivity: val),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Velocidad de desplazamiento (Scroll)',
                      style: TextStyle(fontSize: 13)),
                  Text(
                    '${widget.service.scrollSensitivity.toStringAsFixed(1)}x',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryAccent,
                    ),
                  ),
                ],
              ),
              Slider(
                value: widget.service.scrollSensitivity,
                min: 0.5,
                max: 3.0,
                divisions: 25,
                activeColor: AppTheme.primaryAccent,
                label:
                    '${widget.service.scrollSensitivity.toStringAsFixed(1)}x',
                onChanged: (val) =>
                    widget.service.updateSettings(scrollSensitivity: val),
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
                          style: TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: widget.service.invertScroll,
                    onChanged: (val) =>
                        widget.service.updateSettings(invertScroll: val),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // 3. Opciones de Protocolo y Sincronización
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
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
                        Text('Frecuencia de Keep-Alive',
                            style: TextStyle(fontSize: 13)),
                        Text(
                          'Envío de confirmación tipo 20 al Director',
                          style: TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                  DropdownButton<int>(
                    value: widget.service.keepAliveSeconds,
                    dropdownColor: const Color(0xFF1E2230),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('1 segundo')),
                      DropdownMenuItem(value: 2, child: Text('2 segundos')),
                      DropdownMenuItem(value: 5, child: Text('5 segundos')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        widget.service.updateSettings(keepAliveSeconds: val);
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
                          'Reintentar si se pierde la respuesta UDP del Director',
                          style: TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: widget.service.autoReconnect,
                    onChanged: (val) =>
                        widget.service.updateSettings(autoReconnect: val),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // 4. Herramientas de Red y Diagnóstico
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
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.radar_rounded),
                      label: Text(widget.service.isScanning ? 'Escaneando...' : 'Escanear Red'),
                      onPressed: kIsWeb || widget.service.isScanning
                          ? null
                          : () async {
                              await widget.service.scanNetwork();
                              if (context.mounted) {
                                final count = widget.service.discoveredDevices.length;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      count == 0
                                          ? 'Escaneo completado. No se encontraron nuevos equipos en la red local.'
                                          : 'Escaneo completado: $count equipo(s) detectado(s). Revisa la pestaña Sistemas.',
                                    ),
                                    backgroundColor: count > 0 ? AppTheme.success : AppTheme.primary,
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
                        'Contrato: Header 140B (0x8C), Protocolo v2.x (0x1B), Payload 28B. Cifrado AES desactivado.',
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
