import 'package:flutter/material.dart';

import '../../services/input_director_service.dart';
import '../../theme/app_theme.dart';

class VirtualKeyboard extends StatefulWidget {
  final InputDirectorService service;

  const VirtualKeyboard({super.key, required this.service});

  @override
  State<VirtualKeyboard> createState() => _VirtualKeyboardState();
}

class _VirtualKeyboardState extends State<VirtualKeyboard> {
  final _textController = TextEditingController();
  bool _ctrlActive = false;
  bool _altActive = false;
  bool _shiftActive = false;
  bool _winActive = false;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _sendText() {
    final text = _textController.text;
    if (text.isEmpty) return;
    widget.service.sendText(text);
    _textController.clear();
  }

  void _tapKey(int vkCode) {
    final modifiers = <int>[];
    if (_ctrlActive) modifiers.add(0x11);
    if (_altActive) modifiers.add(0x12);
    if (_shiftActive) modifiers.add(0x10);
    if (_winActive) modifiers.add(0x5b);

    if (modifiers.isNotEmpty) {
      widget.service.sendShortcut(modifiers, vkCode);
      // Desactivar modificadores tras el atajo
      setState(() {
        _ctrlActive = false;
        _altActive = false;
        _shiftActive = false;
        _winActive = false;
      });
    } else {
      widget.service.keyTap(vkCode);
    }
  }

  Widget _keyBtn(
    String label,
    int vkCode, {
    int flex = 1,
    Color? color,
    Color? textColor,
  }) {
    final isConnected = widget.service.isConnected;
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.all(2.5),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: isConnected ? () => _tapKey(vkCode) : null,
          child: Container(
            height: 42,
            decoration: BoxDecoration(
              color: color ?? AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.border),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color:
                    isConnected ? (textColor ?? Colors.white) : Colors.white24,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _modifierBtn(String label, bool active, VoidCallback onToggle) {
    final isConnected = widget.service.isConnected;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(2.5),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: isConnected ? onToggle : null,
          child: Container(
            height: 42,
            decoration: BoxDecoration(
              color: active
                  ? AppTheme.primary.withValues(alpha: 0.35)
                  : AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: active ? AppTheme.primary : AppTheme.border,
                width: active ? 1.5 : 1,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: active ? AppTheme.primaryAccent : Colors.white70,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isConnected = widget.service.isConnected;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: const Border(top: BorderSide(color: AppTheme.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Campo de texto para envío directo
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _textController,
                  enabled: isConnected,
                  decoration: const InputDecoration(
                    hintText: 'Escribe texto para enviar al equipo remoto…',
                    isDense: true,
                    prefixIcon: Icon(Icons.keyboard_rounded, size: 20),
                  ),
                  onSubmitted: (_) => _sendText(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                icon: const Icon(Icons.send_rounded),
                onPressed: isConnected ? _sendText : null,
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Fila F1-F12
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(12, (index) {
                final fNum = index + 1;
                final vk = 0x70 + index; // VK_F1 = 0x70
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: isConnected ? () => _tapKey(vk) : null,
                    child: Container(
                      width: 44,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceVariant,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppTheme.border),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'F$fNum',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 6),

          // Fila 1: Esc, Números 1-0, Backspace
          Row(
            children: [
              _keyBtn('Esc', 0x1b,
                  color: AppTheme.danger.withValues(alpha: 0.2)),
              _keyBtn('1', 0x31),
              _keyBtn('2', 0x32),
              _keyBtn('3', 0x33),
              _keyBtn('4', 0x34),
              _keyBtn('5', 0x35),
              _keyBtn('6', 0x36),
              _keyBtn('7', 0x37),
              _keyBtn('8', 0x38),
              _keyBtn('9', 0x39),
              _keyBtn('0', 0x30),
              _keyBtn('⌫', 0x08, flex: 2, color: AppTheme.surfaceVariant),
            ],
          ),

          // Fila 2: Tab, QWERTY, Supr
          Row(
            children: [
              _keyBtn('Tab', 0x09, flex: 2),
              _keyBtn('Home', 0x24),
              _keyBtn('▲', 0x26),
              _keyBtn('End', 0x23),
              _keyBtn('PgUp', 0x21),
              _keyBtn('PgDn', 0x22),
              _keyBtn('Del', 0x2e,
                  flex: 2, color: AppTheme.danger.withValues(alpha: 0.15)),
            ],
          ),

          // Fila 3: Modificadores y Espacio
          Row(
            children: [
              _modifierBtn(
                'Ctrl',
                _ctrlActive,
                () => setState(() => _ctrlActive = !_ctrlActive),
              ),
              _modifierBtn(
                'Alt',
                _altActive,
                () => setState(() => _altActive = !_altActive),
              ),
              _modifierBtn(
                'Shift',
                _shiftActive,
                () => setState(() => _shiftActive = !_shiftActive),
              ),
              _modifierBtn(
                'Win',
                _winActive,
                () => setState(() => _winActive = !_winActive),
              ),
              _keyBtn('◀', 0x25),
              _keyBtn('▼', 0x28),
              _keyBtn('▶', 0x27),
              _keyBtn('Space', 0x20, flex: 3),
              _keyBtn('Enter', 0x0d,
                  flex: 2, color: AppTheme.primary.withValues(alpha: 0.3)),
            ],
          ),
        ],
      ),
    );
  }
}
