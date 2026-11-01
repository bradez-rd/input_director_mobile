import 'package:flutter/material.dart';

import 'services/input_director_service.dart';
import 'theme/app_theme.dart';
import 'ui/tabs/config_tab.dart';
import 'ui/tabs/control_tab.dart';
import 'ui/tabs/logs_tab.dart';
import 'ui/tabs/macros_tab.dart';
import 'ui/tabs/network_tab.dart';
import 'ui/tabs/profiles_tab.dart';
import 'ui/tabs/security_tab.dart';
import 'ui/tabs/systems_tab.dart';
import 'ui/tabs/virtual_screen_tab.dart';
import 'ui/widgets/app_header.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const InputDirectorRemoteApp());
}

class InputDirectorRemoteApp extends StatelessWidget {
  const InputDirectorRemoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Input Director Remote',
      theme: AppTheme.darkTheme,
      home: const MainNavigationScreen(),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  final InputDirectorService _service = InputDirectorService();
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onServiceUpdate);
  }

  void _onServiceUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _service
      ..removeListener(_onServiceUpdate)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      ControlTab(service: _service),
      SystemsTab(service: _service),
      const VirtualScreenTab(),
      ProfilesTab(service: _service),
      MacrosTab(service: _service),
      SecurityTab(service: _service),
      NetworkTab(service: _service),
      LogsTab(service: _service),
      ConfigTab(service: _service),
    ];

    return Scaffold(
      appBar: AppHeader(
        service: _service,
        onOpenNetworkSettings: () => setState(() => _currentIndex = 8),
        onOpenLogs: () => setState(() => _currentIndex = 7),
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: tabs,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.touch_app_outlined),
            selectedIcon: Icon(Icons.touch_app_rounded),
            label: 'Control',
          ),
          NavigationDestination(
            icon: Icon(Icons.devices_outlined),
            selectedIcon: Icon(Icons.devices_rounded),
            label: 'Sistemas',
          ),
          NavigationDestination(
            icon: Icon(Icons.screenshot_monitor_outlined),
            selectedIcon: Icon(Icons.screenshot_monitor_rounded),
            label: 'Pantalla',
          ),
          NavigationDestination(
            icon: Icon(Icons.dashboard_customize_outlined),
            selectedIcon: Icon(Icons.dashboard_customize_rounded),
            label: 'Perfiles',
          ),
          NavigationDestination(
            icon: Icon(Icons.code_outlined),
            selectedIcon: Icon(Icons.code_rounded),
            label: 'Macros',
          ),
          NavigationDestination(
            icon: Icon(Icons.shield_outlined),
            selectedIcon: Icon(Icons.shield_rounded),
            label: 'Seguridad',
          ),
          NavigationDestination(
            icon: Icon(Icons.wifi_outlined),
            selectedIcon: Icon(Icons.wifi_rounded),
            label: 'Red UDP',
          ),
          NavigationDestination(
            icon: Icon(Icons.terminal_outlined),
            selectedIcon: Icon(Icons.terminal_rounded),
            label: 'Logs',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Config',
          ),
        ],
      ),
    );
  }
}
