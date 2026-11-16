import 'package:flutter/material.dart';

import '../../services/input_director_service.dart';
import '../../theme/app_theme.dart';

class TrackpadSurface extends StatefulWidget {
  final InputDirectorService service;

  const TrackpadSurface({super.key, required this.service});

  @override
  State<TrackpadSurface> createState() => _TrackpadSurfaceState();
}

class _TrackpadSurfaceState extends State<TrackpadSurface> {
  int _pointerCount = 0;

  void _onPanUpdate(DragUpdateDetails details) {
    if (widget.service.isRemotelyDirecting) {
      if (_pointerCount >= 2) {
        // Dos dedos: desplazamiento (scroll vertical)
        final dy = details.delta.dy;
        if (dy.abs() > 0.5) {
          widget.service.mouseScroll((dy * -12).round());
        }
      } else {
        // Un dedo: movimiento de cursor remoto
        widget.service.queueMouseMove(details.delta);
      }
    }
  }

  void _onTap() {
    if (widget.service.isRemotelyDirecting) {
      widget.service.mouseClick('left');
    } else {
      _showDisconnectedFeedback();
    }
  }

  void _onDoubleTap() {
    if (widget.service.isRemotelyDirecting) {
      widget.service.mouseClick('left', count: 2);
    } else {
      _showDisconnectedFeedback();
    }
  }

  void _onLongPress() {
    if (widget.service.isRemotelyDirecting) {
      widget.service.mouseClick('right');
    } else {
      _showDisconnectedFeedback();
    }
  }

  void _showDisconnectedFeedback() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Ningún equipo remoto seleccionado. Conecta o selecciona un equipo en Sistemas o Config.',
        ),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isConnected = widget.service.isConnected;
    final isDirecting = widget.service.isRemotelyDirecting;

    return Column(
      children: [
        // Superficie táctil principal del Trackpad
        Expanded(
          child: Listener(
            onPointerDown: (_) => setState(() => _pointerCount++),
            onPointerUp: (_) =>
                setState(() => _pointerCount = (_pointerCount - 1).clamp(0, 5)),
            onPointerCancel: (_) => setState(() => _pointerCount = 0),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: _onPanUpdate,
              onTap: _onTap,
              onDoubleTap: _onDoubleTap,
              onLongPress: _onLongPress,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xff1c2331),
                      Color(0xff121722),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isConnected
                        ? AppTheme.primary.withValues(alpha: 0.3)
                        : AppTheme.secondary.withValues(alpha: 0.3),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    // Trama sutil de cuadrícula
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _TrackpadGridPainter(),
                      ),
                    ),
                    // Instrucciones táctiles en el centro
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isDirecting
                                ? Icons.touch_app_rounded
                                : Icons.devices_other_rounded,
                            size: 48,
                            color: isDirecting
                                ? AppTheme.primary.withValues(alpha: 0.35)
                                : Colors.white24,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            isDirecting
                                ? 'Controlando: ${widget.service.currentFocusDisplayName}'
                                : 'Touchpad Inactivo · Sin equipo remoto seleccionado',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: isDirecting ? Colors.white70 : Colors.white38,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isDirecting
                                ? '1 toque: Clic · 2 toques: Doble clic\n'
                                  'Pulsación larga: Menú contextual · 2 dedos: Scroll'
                                : 'Conecta un equipo para comenzar a controlar',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white54,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Franja de desplazamiento rápido en el margen derecho
                    Positioned(
                      right: 0,
                      top: 24,
                      bottom: 24,
                      width: 44,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onVerticalDragUpdate: (d) {
                          if (isDirecting) {
                            widget.service
                                .mouseScroll((d.delta.dy * -15).round());
                          }
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            border: const Border(
                              left: BorderSide(
                                color: Colors.white10,
                                width: 1,
                              ),
                            ),
                            color: Colors.white.withValues(alpha: 0.02),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.unfold_more_rounded,
                              size: 20,
                              color: Colors.white24,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Botones físicos de ratón (Izquierdo, Rueda Central, Derecho)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              // Clic Izquierdo
              Expanded(
                flex: 4,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.mouse_rounded, size: 18),
                  label: const Text('Clic Izquierdo'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.surfaceVariant,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: AppTheme.border),
                    ),
                  ),
                  onPressed: _onTap,
                ),
              ),
              const SizedBox(width: 8),

              // Rueda / Clic Central
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.surfaceVariant,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: AppTheme.border),
                    ),
                  ),
                  onPressed: () {
                    if (isDirecting) {
                      widget.service.mouseClick('middle');
                    } else {
                      _showDisconnectedFeedback();
                    }
                  },
                  child: const Icon(Icons.adjust_rounded, size: 20),
                ),
              ),
              const SizedBox(width: 8),

              // Clic Derecho
              Expanded(
                flex: 4,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.menu_rounded, size: 18),
                  label: const Text('Clic Derecho'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.surfaceVariant,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: AppTheme.border),
                    ),
                  ),
                  onPressed: _onLongPress,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TrackpadGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.025)
      ..strokeWidth = 1;

    const step = 32.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
