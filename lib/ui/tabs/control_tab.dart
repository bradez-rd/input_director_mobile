import 'package:flutter/material.dart';

import '../../services/input_director_service.dart';
import '../../theme/app_theme.dart';
import '../widgets/quick_action_bar.dart';
import '../widgets/trackpad_surface.dart';
import '../widgets/virtual_keyboard.dart';

class ControlTab extends StatefulWidget {
  final InputDirectorService service;

  const ControlTab({super.key, required this.service});

  @override
  State<ControlTab> createState() => _ControlTabState();
}

class _ControlTabState extends State<ControlTab> {
  bool _showKeyboard = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Barra de acciones rápidas del sistema
        QuickActionBar(service: widget.service),

        // Barra de herramientas del trackpad (Sensibilidad y Teclado)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Control de sensibilidad
              Row(
                children: [
                  const Icon(Icons.tune_rounded,
                      size: 16, color: Colors.white54),
                  const SizedBox(width: 6),
                  Text(
                    'Sensibilidad: ${widget.service.mouseSensitivity.toStringAsFixed(1)}x',
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                  SizedBox(
                    width: 110,
                    child: Slider(
                      value: widget.service.mouseSensitivity,
                      min: 0.8,
                      max: 3.5,
                      divisions: 27,
                      onChanged: (val) => widget.service.setSensitivity(val),
                    ),
                  ),
                ],
              ),
              // Botón para alternar teclado en pantalla
              ElevatedButton.icon(
                icon: Icon(
                  _showKeyboard
                      ? Icons.keyboard_hide_rounded
                      : Icons.keyboard_rounded,
                  size: 16,
                ),
                label: Text(_showKeyboard ? 'Ocultar' : 'Teclado'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _showKeyboard
                      ? AppTheme.primary
                      : AppTheme.surfaceVariant,
                  foregroundColor: _showKeyboard ? Colors.black : Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () => setState(() => _showKeyboard = !_showKeyboard),
              ),
            ],
          ),
        ),

        // Superficie del Trackpad
        Expanded(
          child: TrackpadSurface(service: widget.service),
        ),

        // Teclado virtual retráctil
        if (_showKeyboard) VirtualKeyboard(service: widget.service),
      ],
    );
  }
}
