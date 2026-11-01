import 'package:flutter/material.dart';

import '../../models/director_macro.dart';
import '../../services/input_director_service.dart';
import '../../theme/app_theme.dart';

class MacrosTab extends StatefulWidget {
  final InputDirectorService service;

  const MacrosTab({super.key, required this.service});

  @override
  State<MacrosTab> createState() => _MacrosTabState();
}

class _MacrosTabState extends State<MacrosTab> {
  final _customKeyController = TextEditingController();
  String _selectedTarget = '-tocurrent';
  String _selectedCategory = 'Todos';

  final List<String> _targets = [
    '-tocurrent',
    '-todirector',
    '-tocurrentclient',
    '-toallclients',
    '-toallsystems',
  ];

  @override
  void dispose() {
    _customKeyController.dispose();
    super.dispose();
  }

  void _sendCustomSequence() {
    final seq = _customKeyController.text.trim();
    if (seq.isEmpty) return;
    widget.service.executeMacro(
      DirectorMacro(
        id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
        name: 'Secuencia Personalizada',
        category: 'Personalizado',
        keySequence: seq,
        target: _selectedTarget,
        icon: Icons.keyboard_rounded,
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Secuencia enviada a $_selectedTarget: $seq'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isConnected = widget.service.isConnected;
    final allMacros = DirectorMacro.defaultMacros();
    final categories = [
      'Todos',
      'Sistema',
      'Herramientas',
      'Productividad',
      'Multimedia'
    ];

    final filteredMacros = _selectedCategory == 'Todos'
        ? allMacros
        : allMacros.where((m) => m.category == _selectedCategory).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Generador de Secuencias SendKeys (IDCmd -sendKeys)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.glassCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.terminal_rounded, color: AppTheme.primary),
                  SizedBox(width: 10),
                  Text(
                    'Constructor de Teclas SendKeys (IDCmd)',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _customKeyController,
                decoration: const InputDecoration(
                  hintText: 'Ejemplo: LeftWin:D|R|LeftWin:U|:W400|N|O|T|E|P|A|D|Enter',
                  labelText: 'Secuencia de Teclas (| como separador)',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  // Selector de Destino
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedTarget,
                      decoration: const InputDecoration(
                        labelText: 'Destino',
                        isDense: true,
                      ),
                      items: _targets.map((t) {
                        String label;
                        switch (t) {
                          case '-tocurrent':
                            label = 'Equipo con foco actual';
                            break;
                          case '-todirector':
                            label = 'Solo al Director';
                            break;
                          case '-tocurrentclient':
                            label = 'Solo al Cliente activo';
                            break;
                          case '-toallclients':
                            label = 'A todos los Clientes';
                            break;
                          case '-toallsystems':
                            label = 'A todos los sistemas';
                            break;
                          default:
                            label = t;
                        }
                        return DropdownMenuItem(value: t, child: Text(label));
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedTarget = val);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.send_rounded, size: 16),
                    label: const Text('Enviar'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 16),
                      textStyle: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    onPressed: isConnected ? _sendCustomSequence : null,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Modificadores admitidos: :D (pulsar), :U (soltar), :Wms (espera en milisegundos).',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // CatÃ¡logo de Macros RÃ¡pidas
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Biblioteca de Macros RÃ¡pidas',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            Text(
              '${filteredMacros.length} disponibles',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Filtro de categorÃ­as
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: categories.map((cat) {
              final isSel = _selectedCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(cat),
                  selected: isSel,
                  selectedColor: AppTheme.primary.withValues(alpha: 0.25),
                  backgroundColor: AppTheme.surfaceVariant,
                  side: BorderSide(
                    color: isSel ? AppTheme.primary : AppTheme.border,
                  ),
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),

        // Lista de tarjetas de macros
        ...filteredMacros.map((macro) => _buildMacroCard(macro)),
      ],
    );
  }

  Widget _buildMacroCard(DirectorMacro macro) {
    final isConnected = widget.service.isConnected;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.glassCard(),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(macro.icon, color: AppTheme.primaryAccent, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      macro.name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceVariant,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        macro.category,
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  macro.description.isNotEmpty
                      ? macro.description
                      : macro.keySequence,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.play_arrow_rounded, size: 16),
            label: const Text('Lanzar'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.surfaceVariant,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            onPressed: isConnected
                ? () {
                    widget.service.executeMacro(macro);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Macro ejecutada: ${macro.name}'),
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  }
                : null,
          ),
        ],
      ),
    );
  }
}
