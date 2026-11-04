import 'package:flutter/material.dart';

import '../../services/android_virtual_display_service.dart';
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
    if (widget.service.isConnected) {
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
    } else {
      // Modo local en la propia tablet ("sobre sí mismo")
      if (_pointerCount >= 2) {
        final dy = details.delta.dy;
        if (dy.abs() > 0.5) {
          AndroidVirtualDisplayService().mouseScroll(0, dy * -10);
        }
      } else {
        AndroidVirtualDisplayService().updateMousePosition(
          details.delta.dx,
          details.delta.dy,
          sensitivity: widget.service.mouseSensitivity,
        );
      }
    }
  }

  void _onTap() {
    if (widget.service.isConnected) {
      widget.service.mouseClick('left');
    } else {
      AndroidVirtualDisplayService().mouseClick(isRightClick: false);
    }
  }

  void _onDoubleTap() {
    if (widget.service.isConnected) {
      widget.service.mouseClick('left', count: 2);
    } else {
      AndroidVirtualDisplayService().mouseDoubleClick();
    }
  }

  void _onLongPress() {
    if (widget.service.isConnected) {
      widget.service.mouseClick('right');
    } else {
      AndroidVirtualDisplayService().mouseClick(isRightClick: true);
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
                            isConnected
                                ? Icons.touch_app_rounded
                                : Icons.tablet_android_rounded,
                            size: 48,
                            color: isConnected
                                ? AppTheme.primary.withValues(alpha: 0.35)
                                : AppTheme.secondary.withValues(alpha: 0.35),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            isConnected
                                ? 'Trackpad Activo · PC Director'
                                : 'Trackpad Local · Tablet Android ("sobre sí mismo")',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '1 toque: Clic · 2 toques: Doble clic\n'
                            'Pulsación larga: Menú contextual · 2 dedos: Scroll',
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
                          if (isConnected) {
                            widget.service
                                .mouseScroll((d.delta.dy * -15).round());
                          } else {
                            AndroidVirtualDisplayService()
                                .mouseScroll(0, d.delta.dy * -12);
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
                    if (isConnected) {
                      widget.service.mouseClick('middle');
                    } else {
                      AndroidVirtualDisplayService().mouseScroll(0, -60);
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
