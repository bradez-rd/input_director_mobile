import 'package:flutter/material.dart';

import '../../services/input_director_service.dart';
import 'systems_tab.dart';

/// Pestaña de Configuración unificada con Sistemas.
/// Muestra directamente la sub-pestaña de Ajustes y Protocolo dentro de SystemsTab.
class ConfigTab extends StatelessWidget {
  final InputDirectorService service;

  const ConfigTab({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    return SystemsTab(
      service: service,
      initialTabIndex: 1,
    );
  }
}
