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
    if (!widget.service.isConnected) return;
    if (_pointerCount >= 2) {
      // Dos dedos: desplazamiento (scroll vertical)
      final dy = details.delta.dy;
      if (dy.abs() > 0.5) {
        widget.service.mouseScroll((dy * -12).round());
      }
    } else {
      // Un dedo: movimiento de cursor
      widget.service.queueMouseMove(details.delta);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isConnected = widget.service.isConnected;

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
              onPanUpdate: isConnected ? _onPanUpdate : null,
              onTap:
                  isConnected ? () => widget.service.mouseClick('left') : null,
              onDoubleTap: isConnected
                  ? () => widget.service.mouseClick('left', count: 2)
                  : null,
              onLongPress:
                  isConnected ? () => widget.service.mouseClick('right') : null,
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
                        : AppTheme.border,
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
                            isConnected
                                ? Icons.touch_app_rounded
                                : Icons.phonelink_off_rounded,
                            size: 48,
                            color: isConnected
                                ? AppTheme.primary.withValues(alpha: 0.35)
                                : Colors.white24,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            isConnected
                                ? 'Desliza para mover · Toque: Clic izquierdo\nDos dedos: Desplazar rueda · Mantén: Clic derecho'
                                : 'Conecta con el Director para activar el trackpad',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color:
                                  isConnected ? Colors.white54 : Colors.white30,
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
                        onVerticalDragUpdate: isConnected
                            ? (d) => widget.service
                                .mouseScroll((d.delta.dy * -15).round())
                            : null,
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
                  onPressed: isConnected
                      ? () => widget.service.mouseClick('left')
                      : null,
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
                  onPressed: isConnected
                      ? () => widget.service.mouseClick('middle')
                      : null,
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
                  onPressed: isConnected
                      ? () => widget.service.mouseClick('right')
                      : null,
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
