import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../services/input_director_service.dart';
import '../../models/native_log_entry.dart';
import '../../theme/app_theme.dart';

class NetworkTab extends StatefulWidget {
  final InputDirectorService service;

  const NetworkTab({super.key, required this.service});

  @override
  State<NetworkTab> createState() => _NetworkTabState();
}

class _NetworkTabState extends State<NetworkTab> {
  final _hostController = TextEditingController();
  final _portController = TextEditingController(text: '31234');
  final _clientNameController = TextEditingController(text: 'TABLET-ID');

  @override
  void dispose() {
    _hostController.dispose();
    _portController.dispose();
    _clientNameController.dispose();
    super.dispose();
  }

  void _connect() {
    final host = _hostController.text.trim();
    if (host.isEmpty) return;
    widget.service.connectNative(
      host,
      port: int.tryParse(_portController.text.trim()) ?? 31234,
      clientName: _clientNameController.text.trim().isEmpty
          ? 'TABLET-ID'
          : _clientNameController.text.trim(),
    );
  }

  Future<void> _scanLocalNetwork() async {
    await widget.service.inspectLocalNetwork();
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
            child: const Text(
              'Vista web: el navegador no permite conexiones UDP directas. Para controlar Input Director usa el APK Android.',
              style: TextStyle(color: AppTheme.warning, height: 1.4),
            ),
          ),
          const SizedBox(height: 16),
        ],
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(Icons.memory_rounded, color: AppTheme.primary),
                SizedBox(width: 10),
                Text('UDP nativo de Input Director',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ]),
              SizedBox(height: 10),
              Text(
                'Conexión directa al protocolo binario de Input Director. No usa servidor puente, HTTP, WebSocket ni IDCmd.',
                style:
                    TextStyle(fontSize: 12, color: Colors.white70, height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(),
          child: Column(
            children: [
              TextField(
                controller: _hostController,
                enabled: !connected,
                decoration: const InputDecoration(
                  labelText: 'IP o nombre del PC Director',
                  hintText: '192.168.1.50',
                  prefixIcon: Icon(Icons.dns_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _portController,
                enabled: !connected,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Puerto UDP',
                  hintText: '31234',
                  prefixIcon: Icon(Icons.numbers_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _clientNameController,
                enabled: !connected,
                decoration: const InputDecoration(
                  labelText: 'Nombre autorizado en Input Director',
                  hintText: 'TABLET-ID',
                  prefixIcon: Icon(Icons.badge_rounded),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: Icon(
                      connected ? Icons.link_off_rounded : Icons.power_rounded),
                  label: Text(connected ? 'Desconectar' : 'Conectar por UDP'),
                  onPressed: kIsWeb
                      ? null
                      : (connected ? widget.service.disconnect : _connect),
                ),
              ),
              const SizedBox(height: 10),
              Text(state.statusMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: connected ? AppTheme.success : Colors.white60,
                  )),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: kIsWeb ? null : _scanLocalNetwork,
                icon: const Icon(Icons.radar_rounded),
                label: const Text('Escanear red local'),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed:
                  widget.service.logs.isEmpty ? null : widget.service.clearLogs,
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Limpiar'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'El escaneo enumera las interfaces IPv4 del teléfono. UDP no permite determinar de forma fiable qué PCs tienen el puerto abierto sin una respuesta del protocolo Input Director.',
          style: TextStyle(
              fontSize: 11, color: Colors.white.withValues(alpha: 0.55)),
        ),
        const SizedBox(height: 12),
        _NativeLogPanel(entries: widget.service.logs),
        const SizedBox(height: 16),
        const Text(
          'En Input Director autoriza este nombre de cliente y permite UDP 31234 en el firewall. El protocolo nativo transmite ratón y teclado; cambios de perfil, espejo y foco por IDCmd no forman parte de esta app.',
          style: TextStyle(fontSize: 12, color: Colors.white60, height: 1.45),
        ),
      ],
    );
  }
}

class _NativeLogPanel extends StatelessWidget {
  final List<NativeLogEntry> entries;

  const _NativeLogPanel({required this.entries});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppTheme.glassCard(),
      child: Material(
        color: Colors.transparent,
        child: ExpansionTile(
          leading: const Icon(Icons.terminal_rounded, color: AppTheme.primary),
          title: const Text('Logs de diagnóstico UDP'),
          subtitle: Text(entries.isEmpty
              ? 'Aún no hay eventos.'
              : '${entries.length} evento(s)'),
          children: [
            if (entries.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                    'Conecta y mueve el trackpad para registrar paquetes.',
                    style: TextStyle(color: Colors.white54)),
              )
            else
              SizedBox(
                height: 220,
                child: ListView.builder(
                  reverse: false,
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    final color = switch (entry.level) {
                      NativeLogLevel.success => AppTheme.success,
                      NativeLogLevel.warning => AppTheme.warning,
                      NativeLogLevel.error => AppTheme.danger,
                      NativeLogLevel.info => Colors.white70,
                    };
                    final time =
                        '${entry.timestamp.hour.toString().padLeft(2, '0')}:${entry.timestamp.minute.toString().padLeft(2, '0')}:${entry.timestamp.second.toString().padLeft(2, '0')}';
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                      child: Text('[$time] ${entry.message}',
                          style: TextStyle(fontSize: 11, color: color)),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
