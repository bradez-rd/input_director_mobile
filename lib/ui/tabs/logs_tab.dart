import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/native_log_entry.dart';
import '../../services/input_director_service.dart';
import '../../theme/app_theme.dart';

class LogsTab extends StatefulWidget {
  final InputDirectorService service;

  const LogsTab({super.key, required this.service});

  @override
  State<LogsTab> createState() => _LogsTabState();
}

class _LogsTabState extends State<LogsTab> {
  final TextEditingController _searchController = TextEditingController();
  NativeLogLevel? _selectedLevel;
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<NativeLogEntry> _getFilteredLogs() {
    final query = _searchController.text.trim().toLowerCase();
    return widget.service.logs.where((entry) {
      if (_selectedLevel != null && entry.level != _selectedLevel) {
        return false;
      }
      if (query.isNotEmpty && !entry.message.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<void> _copyLogsToClipboard(BuildContext context) async {
    final text = widget.service.exportLogsText();
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${widget.service.logs.length} eventos copiados al portapapeles.',
          ),
          backgroundColor: AppTheme.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _confirmClearLogs(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E2230),
        title: const Row(
          children: [
            Icon(Icons.delete_sweep_rounded, color: AppTheme.danger),
            SizedBox(width: 8),
            Text('¿Limpiar registro de logs?'),
          ],
        ),
        content: const Text(
          'Se eliminarán todos los eventos y trazas registradas en esta sesión.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () {
              widget.service.clearLogs();
              Navigator.of(ctx).pop();
            },
            child: const Text('Limpiar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final logs = _getFilteredLogs();
    final totalCount = widget.service.logs.length;
    final errorCount = widget.service.logs
        .where((e) => e.level == NativeLogLevel.error)
        .length;
    final warningCount = widget.service.logs
        .where((e) => e.level == NativeLogLevel.warning)
        .length;

    return Column(
      children: [
        // Panel superior de métricas
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: _MetricBadge(
                  label: 'Eventos',
                  value: '$totalCount',
                  icon: Icons.list_alt_rounded,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricBadge(
                  label: 'Enviados',
                  value: '${widget.service.packetsSent}',
                  icon: Icons.arrow_upward_rounded,
                  color: AppTheme.secondary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricBadge(
                  label: 'Recibidos',
                  value: '${widget.service.packetsReceived}',
                  icon: Icons.arrow_downward_rounded,
                  color: AppTheme.success,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricBadge(
                  label: 'Errores',
                  value: '$errorCount',
                  icon: Icons.error_outline_rounded,
                  color: errorCount > 0 ? AppTheme.danger : Colors.white38,
                ),
              ),
            ],
          ),
        ),

        // Barra de búsqueda y acciones
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Filtrar mensajes por texto…',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 16),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Copiar todo al portapapeles',
                icon: const Icon(Icons.copy_all_rounded, size: 20),
                onPressed:
                    totalCount == 0 ? null : () => _copyLogsToClipboard(context),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                tooltip: 'Limpiar historial',
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                onPressed:
                    totalCount == 0 ? null : () => _confirmClearLogs(context),
              ),
            ],
          ),
        ),

        // Chips de filtro por nivel
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              FilterChip(
                selected: _selectedLevel == null,
                label: Text('Todos ($totalCount)'),
                onSelected: (_) => setState(() => _selectedLevel = null),
              ),
              const SizedBox(width: 6),
              FilterChip(
                selected: _selectedLevel == NativeLogLevel.info,
                avatar: const Icon(Icons.info_outline_rounded,
                    size: 16, color: Colors.white70),
                label: const Text('Info'),
                onSelected: (_) =>
                    setState(() => _selectedLevel = NativeLogLevel.info),
              ),
              const SizedBox(width: 6),
              FilterChip(
                selected: _selectedLevel == NativeLogLevel.success,
                avatar: const Icon(Icons.check_circle_outline_rounded,
                    size: 16, color: AppTheme.success),
                label: const Text('Éxito'),
                onSelected: (_) =>
                    setState(() => _selectedLevel = NativeLogLevel.success),
              ),
              const SizedBox(width: 6),
              FilterChip(
                selected: _selectedLevel == NativeLogLevel.warning,
                avatar: const Icon(Icons.warning_amber_rounded,
                    size: 16, color: AppTheme.warning),
                label: Text('Avisos ($warningCount)'),
                onSelected: (_) =>
                    setState(() => _selectedLevel = NativeLogLevel.warning),
              ),
              const SizedBox(width: 6),
              FilterChip(
                selected: _selectedLevel == NativeLogLevel.error,
                avatar: const Icon(Icons.error_outline_rounded,
                    size: 16, color: AppTheme.danger),
                label: Text('Errores ($errorCount)'),
                onSelected: (_) =>
                    setState(() => _selectedLevel = NativeLogLevel.error),
              ),
            ],
          ),
        ),

        const Divider(height: 1),

        // Lista de eventos de terminal
        Expanded(
          child: logs.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.terminal_rounded,
                        size: 48,
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        totalCount == 0
                            ? 'No hay eventos registrados aún.'
                            : 'Ningún evento coincide con el filtro.',
                        style: const TextStyle(color: Colors.white54),
                      ),
                      if (totalCount == 0) ...[
                        const SizedBox(height: 6),
                        const Text(
                          'Conecta por UDP o mueve el cursor para generar paquetes.',
                          style: TextStyle(color: Colors.white38, fontSize: 12),
                        ),
                      ],
                    ],
                  ),
                )
              : ListView.separated(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: logs.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, color: Colors.white.withValues(alpha: 0.05)),
                  itemBuilder: (context, index) {
                    final entry = logs[index];
                    return _LogEntryRow(entry: entry);
                  },
                ),
        ),
      ],
    );
  }
}

class _MetricBadge extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _MetricBadge({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF161922),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: Colors.white54,
            ),
          ),
        ],
      ),
    );
  }
}

class _LogEntryRow extends StatelessWidget {
  final NativeLogEntry entry;

  const _LogEntryRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final t = entry.timestamp;
    final timeStr =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}.${t.millisecond.toString().padLeft(3, '0')}';

    final (color, icon, badgeText) = switch (entry.level) {
      NativeLogLevel.success => (
          AppTheme.success,
          Icons.check_circle_rounded,
          'OK'
        ),
      NativeLogLevel.warning => (
          AppTheme.warning,
          Icons.warning_amber_rounded,
          'WARN'
        ),
      NativeLogLevel.error => (
          AppTheme.danger,
          Icons.error_outline_rounded,
          'ERR'
        ),
      NativeLogLevel.info => (
          AppTheme.primary,
          Icons.info_outline_rounded,
          'INFO'
        ),
    };

    return InkWell(
      onLongPress: () {
        Clipboard.setData(ClipboardData(text: '[$timeStr] ${entry.message}'));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Línea copiada al portapapeles.'),
            duration: Duration(seconds: 1),
          ),
        );
      },
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                badgeText,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: color,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              timeStr,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.white38,
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SelectableText(
                entry.message,
                style: TextStyle(
                  fontSize: 12,
                  color: color == AppTheme.primary ? Colors.white70 : color,
                  height: 1.3,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
