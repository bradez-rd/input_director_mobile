import 'package:flutter/material.dart';

import '../../models/android_display_info.dart';
import '../../services/android_virtual_display_service.dart';
import '../../theme/app_theme.dart';

class VirtualScreenTab extends StatefulWidget {
  const VirtualScreenTab({super.key});

  @override
  State<VirtualScreenTab> createState() => _VirtualScreenTabState();
}

class _VirtualScreenTabState extends State<VirtualScreenTab> {
  final _vdService = AndroidVirtualDisplayService();
  final _textInjectController = TextEditingController();

  AndroidDisplayInfo _displayInfo = AndroidDisplayInfo.fallback();
  bool _overlayAllowed = false;
  bool _overlayRunning = false;
  bool _accessibilityRunning = false;
  bool _isLoading = true;
  String _virtualDisplayStatus = 'Inactivo';

  @override
  void initState() {
    super.initState();
    _refreshState();
  }

  @override
  void dispose() {
    _textInjectController.dispose();
    super.dispose();
  }

  Future<void> _refreshState() async {
    setState(() => _isLoading = true);
    final info = await _vdService.getDisplayInfo();
    final overlayAllowed = await _vdService.checkOverlayPermission();
    final overlayRunning = await _vdService.isOverlayRunning();
    final accessibilityRunning =
        await _vdService.checkAccessibilityPermission();

    if (mounted) {
      setState(() {
        _displayInfo = info;
        _overlayAllowed = overlayAllowed;
        _overlayRunning = overlayRunning;
        _accessibilityRunning = accessibilityRunning;
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleOverlay() async {
    if (!_overlayAllowed) {
      await _vdService.requestOverlayPermission();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Concede el permiso de superposición para mostrar el mouse flotante.'),
        ),
      );
      return;
    }

    if (_overlayRunning) {
      await _vdService.stopOverlayService();
    } else {
      await _vdService.startOverlayService();
    }
    await _refreshState();
  }

  Future<void> _createVirtualDisplayDemo() async {
    final res = await _vdService.createVirtualDisplay(
      width: _displayInfo.widthPixels,
      height: _displayInfo.heightPixels,
      dpi: _displayInfo.densityDpi,
      name: 'InputDirector_Screen2',
    );

    if (mounted) {
      setState(() {
        if (res != null && res['success'] == true) {
          _virtualDisplayStatus =
              'VirtualDisplay Creado (ID: ${res['displayId']})';
        } else {
          _virtualDisplayStatus = 'Error al crear VirtualDisplay';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. Detección de Pantalla Física
        _buildDisplayCard(),
        const SizedBox(height: 16),

        // 2. Control de Superposición (Overlay) y Permiso
        // 3. Servicio de Accesibilidad (Inyección Real)
        _buildAccessibilityCard(),
        const SizedBox(height: 16),

        // 4. Mouse Virtual y Acciones del Sistema
        _buildVirtualMousePadCard(),
        const SizedBox(height: 16),

        // 5. Inyección de Texto en Aplicaciones Externas
        _buildTextInjectionCard(),
        const SizedBox(height: 16),

        // 6. Análisis Técnico de Pantalla Virtual
        _buildVirtualDisplayAnalysisCard(),
      ],
    );
  }

  Widget _buildDisplayCard() {
    return Container(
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
                  Icon(Icons.screenshot_monitor_rounded,
                      color: AppTheme.primary),
                  SizedBox(width: 10),
                  Text(
                    'Detección de Pantalla Android',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded, size: 20),
                onPressed: _refreshState,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildMetricRow('Resolución Física:',
              '${_displayInfo.widthPixels} × ${_displayInfo.heightPixels} px'),
          _buildMetricRow('Densidad de Pantalla:',
              '${_displayInfo.densityDpi} DPI (${_displayInfo.density.toStringAsFixed(1)}x)'),
          _buildMetricRow('Frecuencia de Actualización:',
              '${_displayInfo.refreshRate.toStringAsFixed(0)} Hz'),
          _buildMetricRow('Orientación y Giro:',
              '${_displayInfo.orientation.toUpperCase()} (${_displayInfo.rotation}°)'),
          _buildMetricRow('Soporte HDR:', _displayInfo.isHdr ? 'Sí' : 'No'),
          _buildMetricRow('Pantallas Detectadas en el Dispositivo:',
              '${_displayInfo.totalDisplays} display(s) activo(s)'),
        ],
      ),
    );
  }

  // Kept only as dormant permission setup code for existing installs; it is
  // intentionally not reachable from the UI. The cursor now starts with focus.
  // ignore: unused_element
  Widget _buildOverlayCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.glassCard(
        customBorder: Border.all(
          color: _overlayRunning ? AppTheme.primary : AppTheme.border,
          width: _overlayRunning ? 1.5 : 1,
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
                  Icon(Icons.layers_rounded,
                      color:
                          _overlayRunning ? AppTheme.primary : Colors.white70),
                  const SizedBox(width: 10),
                  const Text(
                    'Superposición Flotante (Overlay)',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              Switch(
                value: _overlayRunning,
                activeThumbColor: AppTheme.primary,
                onChanged: (_) => _toggleOverlay(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Dibuja un cursor de mouse interactivo y un panel de control flotante que permanece visible encima de cualquier aplicación externa.',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                _overlayAllowed
                    ? Icons.check_circle_rounded
                    : Icons.warning_amber_rounded,
                size: 16,
                color: _overlayAllowed ? AppTheme.success : AppTheme.warning,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _overlayAllowed
                      ? 'Permiso SYSTEM_ALERT_WINDOW concedido.'
                      : 'Permiso de superposición pendiente. Tócalo para concederlo.',
                  style: TextStyle(
                    fontSize: 11,
                    color:
                        _overlayAllowed ? AppTheme.success : AppTheme.warning,
                  ),
                ),
              ),
              if (!_overlayAllowed)
                TextButton(
                  onPressed: () => _vdService.requestOverlayPermission(),
                  child: const Text('Autorizar'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAccessibilityCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.glassCard(
        customBorder: Border.all(
          color: _accessibilityRunning ? AppTheme.success : AppTheme.border,
          width: _accessibilityRunning ? 1.5 : 1,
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
                  Icon(Icons.accessibility_new_rounded,
                      color: _accessibilityRunning
                          ? AppTheme.success
                          : AppTheme.warning),
                  const SizedBox(width: 10),
                  const Text(
                    'Servicio de Accesibilidad',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _accessibilityRunning
                      ? AppTheme.success.withValues(alpha: 0.15)
                      : AppTheme.warning.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _accessibilityRunning ? 'ACTIVO' : 'INACTIVO',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: _accessibilityRunning
                        ? AppTheme.success
                        : AppTheme.warning,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Permite al cursor de Input Director realizar clics reales, doble clics, desplazamientos (scroll) y arrastrar sobre aplicaciones nativas externas usando la API dispatchGesture.',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.6),
            ),
          ),
          if (!_accessibilityRunning) ...[
            const SizedBox(height: 10),
            ElevatedButton.icon(
              icon: const Icon(Icons.settings_rounded, size: 16),
              label: const Text('Activar en Ajustes de Android'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.warning.withValues(alpha: 0.2),
                foregroundColor: AppTheme.warning,
              ),
              onPressed: () => _vdService.requestAccessibilityPermission(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVirtualMousePadCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.glassCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.mouse_rounded, color: AppTheme.secondary),
              SizedBox(width: 10),
              Text(
                'Control del Mouse Flotante',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Área táctil de arrastre para mover el puntero flotante
          Container(
            height: 140,
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.border),
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) => _vdService.updateMousePosition(
                d.delta.dx,
                d.delta.dy,
                sensitivity: 1.2,
              ),
              child: const Center(
                child: Text(
                  'Desliza aquí para mover el cursor flotante en pantalla',
                  style: TextStyle(fontSize: 12, color: Colors.white54),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Botones de acción del mouse
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.surfaceVariant,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _vdService.mouseClick(isRightClick: false),
                  child: const Text('Clic Izquierdo'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.surfaceVariant,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _vdService.mouseDoubleClick(),
                  child: const Text('Doble Clic'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.surfaceVariant,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _vdService.mouseClick(isRightClick: true),
                  child: const Text('Clic Derecho'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Acciones globales del sistema
          Row(
            children: [
              Expanded(
                child: ActionChip(
                  avatar: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: const Text('Atrás'),
                  onPressed: () => _vdService.performGlobalAction('back'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ActionChip(
                  avatar: const Icon(Icons.home_rounded, size: 16),
                  label: const Text('Inicio'),
                  onPressed: () => _vdService.performGlobalAction('home'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ActionChip(
                  avatar: const Icon(Icons.view_array_rounded, size: 16),
                  label: const Text('Recientes'),
                  onPressed: () => _vdService.performGlobalAction('recents'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ActionChip(
                  avatar:
                      const Icon(Icons.center_focus_strong_rounded, size: 16),
                  label: const Text('Centrar'),
                  onPressed: () => _vdService.setMousePosition(
                    (_displayInfo.widthPixels / 2),
                    (_displayInfo.heightPixels / 2),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTextInjectionCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.glassCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.keyboard_alt_rounded, color: AppTheme.primary),
              SizedBox(width: 10),
              Text(
                'Inyección de Teclado en Apps Externas',
                style: TextStyle(
                  fontSize: 15,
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
                child: TextField(
                  controller: _textInjectController,
                  decoration: const InputDecoration(
                    hintText: 'Texto para enviar al campo activo en Android…',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                icon: const Icon(Icons.send_rounded, size: 16),
                label: const Text('Inyectar'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.black,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                ),
                onPressed: () async {
                  final text = _textInjectController.text;
                  if (text.isEmpty) return;
                  final ok = await _vdService.injectText(text);
                  _textInjectController.clear();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(ok
                            ? 'Texto inyectado con éxito en el campo enfocado.'
                            : 'No se detectó un campo de texto activo con foco en pantalla.'),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Utiliza AccessibilityNodeInfo.ACTION_SET_TEXT para escribir directamente en campos de texto de otras aplicaciones.',
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVirtualDisplayAnalysisCard() {
    return Container(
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
                  Icon(Icons.tv_rounded, color: AppTheme.secondary),
                  SizedBox(width: 10),
                  Text(
                    'Pantalla Virtual (DisplayManager)',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.surfaceVariant,
                  foregroundColor: Colors.white,
                ),
                onPressed: _createVirtualDisplayDemo,
                child: const Text('Probar Display'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Estado: $_virtualDisplayStatus',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.primaryAccent,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'LIMITACIONES Y ARQUITECTURA DEL SISTEMA ANDROID:\n\n'
              '• DisplayManager.createVirtualDisplay() crea una pantalla virtual privada con un Surface de respaldo.\n'
              '• En Android sin root, el sistema operativo NO lanza aplicaciones externas en un VirtualDisplay de terceros a menos que se active el "Modo Escritorio" en Opciones de Desarrollador o mediante comando ADB:\n'
              '  adb shell settings put global force_desktop_mode_on_external_displays 1\n'
              '• La solución práctica y robusta consiste en registrar la pantalla de Android en la cuadrícula de Input Director y operar con el cursor flotante y la inyección por accesibilidad.',
              style: TextStyle(
                fontSize: 11,
                color: Colors.white70,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricRow(String label, String value) {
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
}
