import 'package:flutter/material.dart';

class DirectorMacro {
  final String id;
  final String name;
  final String category;
  final String keySequence;
  final String target;
  final IconData icon;
  final String description;

  const DirectorMacro({
    required this.id,
    required this.name,
    required this.category,
    required this.keySequence,
    this.target = '-tocurrent',
    required this.icon,
    this.description = '',
  });

  static List<DirectorMacro> defaultMacros() => const [
        // Sistema
        DirectorMacro(
          id: 'lock_workstation',
          name: 'Bloquear PC (Win+L)',
          category: 'Sistema',
          keySequence: 'LeftWin:D|L|LeftWin:U',
          icon: Icons.lock_outline_rounded,
          description: 'Bloquea la sesión de Windows en el equipo actual.',
        ),
        DirectorMacro(
          id: 'task_manager',
          name: 'Administrador de Tareas',
          category: 'Sistema',
          keySequence: 'LeftCtrl:D|LeftShift:D|Esc|:U',
          icon: Icons.speed_rounded,
          description: 'Abre el administrador de tareas (Ctrl+Shift+Esc).',
        ),
        DirectorMacro(
          id: 'show_desktop',
          name: 'Mostrar Escritorio',
          category: 'Sistema',
          keySequence: 'LeftWin:D|D|LeftWin:U',
          icon: Icons.desktop_windows_rounded,
          description: 'Minimiza todas las ventanas (Win+D).',
        ),
        DirectorMacro(
          id: 'run_dialog',
          name: 'Ejecutar (Win+R)',
          category: 'Sistema',
          keySequence: 'LeftWin:D|R|LeftWin:U',
          icon: Icons.play_arrow_rounded,
          description: 'Abre la ventana Ejecutar de Windows.',
        ),
        DirectorMacro(
          id: 'open_cmd',
          name: 'Terminal CMD',
          category: 'Herramientas',
          keySequence: 'LeftWin:D|R|LeftWin:U|:W400|C|M|D|Enter',
          icon: Icons.terminal_rounded,
          description: 'Abre una consola de comandos en el equipo remoto.',
        ),
        DirectorMacro(
          id: 'open_powershell',
          name: 'PowerShell',
          category: 'Herramientas',
          keySequence: 'LeftWin:D|R|LeftWin:U|:W400|P|O|W|E|R|S|H|E|L|L|Enter',
          icon: Icons.code_rounded,
          description: 'Abre Windows PowerShell.',
        ),
        DirectorMacro(
          id: 'file_explorer',
          name: 'Explorador de Archivos',
          category: 'Productividad',
          keySequence: 'LeftWin:D|E|LeftWin:U',
          icon: Icons.folder_open_rounded,
          description: 'Abre el explorador de archivos (Win+E).',
        ),
        DirectorMacro(
          id: 'snip_tool',
          name: 'Captura de Pantalla',
          category: 'Herramientas',
          keySequence: 'LeftWin:D|LeftShift:D|S|:U',
          icon: Icons.screenshot_monitor_rounded,
          description: 'Activa la herramienta de recorte de Windows.',
        ),
        DirectorMacro(
          id: 'close_active_window',
          name: 'Cerrar Ventana (Alt+F4)',
          category: 'Productividad',
          keySequence: 'LeftAlt:D|F4|LeftAlt:U',
          icon: Icons.close_fullscreen_rounded,
          description: 'Cierra la ventana activa.',
        ),
        DirectorMacro(
          id: 'media_play_pause',
          name: 'Play / Pausa Multimedia',
          category: 'Multimedia',
          keySequence: 'PlayPause',
          target: '-toallsystems',
          icon: Icons.play_circle_filled_rounded,
          description: 'Alterna reproducción multimedia en todos los equipos.',
        ),
        DirectorMacro(
          id: 'media_mute',
          name: 'Silenciar Volumen',
          category: 'Multimedia',
          keySequence: 'VolumeMute',
          target: '-toallsystems',
          icon: Icons.volume_off_rounded,
          description: 'Silencia el volumen.',
        ),
        DirectorMacro(
          id: 'media_vol_up',
          name: 'Subir Volumen',
          category: 'Multimedia',
          keySequence: 'VolumeUp',
          icon: Icons.volume_up_rounded,
          description: 'Incrementa el volumen.',
        ),
        DirectorMacro(
          id: 'media_vol_down',
          name: 'Bajar Volumen',
          category: 'Multimedia',
          keySequence: 'VolumeDown',
          icon: Icons.volume_down_rounded,
          description: 'Reduce el volumen.',
        ),
      ];
}
