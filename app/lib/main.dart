import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/dashboard_screen.dart';
import 'screens/destinations_screen.dart';
import 'screens/github_setup_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/sources_screen.dart';
import 'services/forwarder_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ConfigForwarderApp());
}

class ConfigForwarderApp extends StatefulWidget {
  const ConfigForwarderApp({super.key});

  @override
  State<ConfigForwarderApp> createState() => _ConfigForwarderAppState();
}

class _ConfigForwarderAppState extends State<ConfigForwarderApp> {
  final ForwarderController _controller = ForwarderController();

  @override
  void initState() {
    super.initState();
    _controller.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF0F766E);
    return MaterialApp(
      title: 'مدیریت فورواردر کانفیگ',
      debugShowCheckedModeBanner: false,
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: seed,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: seed,
        brightness: Brightness.dark,
      ),
      home: HomeShell(controller: _controller),
    );
  }
}

class HomeShell extends StatefulWidget {
  final ForwarderController controller;

  const HomeShell({super.key, required this.controller});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  static const _titles = [
    'داشبورد وضعیت',
    'کانال‌های مبدا',
    'کانال‌های مقصد',
    'تنظیمات و زمان‌بندی',
    'اتصال گیت‌هاب',
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final pages = [
          DashboardScreen(
            controller: widget.controller,
            onOpenSetup: () => setState(() => _selectedIndex = 4),
          ),
          SourcesScreen(controller: widget.controller),
          DestinationsScreen(controller: widget.controller),
          SettingsScreen(controller: widget.controller),
          GithubSetupScreen(controller: widget.controller),
        ];

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 760;

            return Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                appBar: AppBar(
                  title: Text(_titles[_selectedIndex]),
                  actions: [
                    if (widget.controller.isLoading || widget.controller.isSaving)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      ),
                    IconButton(
                      tooltip: 'همگام‌سازی با گیت‌هاب',
                      icon: const Icon(Icons.sync_rounded),
                      onPressed: widget.controller.connection.isConfigured
                          ? widget.controller.refreshAll
                          : null,
                    ),
                  ],
                ),
                body: isWide
                    ? Row(
                        children: [
                          NavigationRail(
                            selectedIndex: _selectedIndex,
                            onDestinationSelected: (i) =>
                                setState(() => _selectedIndex = i),
                            labelType: NavigationRailLabelType.all,
                            destinations: const [
                              NavigationRailDestination(
                                icon: Icon(Icons.dashboard_outlined),
                                selectedIcon: Icon(Icons.dashboard_rounded),
                                label: Text('داشبورد'),
                              ),
                              NavigationRailDestination(
                                icon: Icon(Icons.download_outlined),
                                selectedIcon: Icon(Icons.download_rounded),
                                label: Text('مبداها'),
                              ),
                              NavigationRailDestination(
                                icon: Icon(Icons.campaign_outlined),
                                selectedIcon: Icon(Icons.campaign_rounded),
                                label: Text('مقصدها'),
                              ),
                              NavigationRailDestination(
                                icon: Icon(Icons.tune_outlined),
                                selectedIcon: Icon(Icons.tune_rounded),
                                label: Text('تنظیمات'),
                              ),
                              NavigationRailDestination(
                                icon: Icon(Icons.cloud_outlined),
                                selectedIcon: Icon(Icons.cloud_done_rounded),
                                label: Text('گیت‌هاب'),
                              ),
                            ],
                          ),
                          const VerticalDivider(width: 1),
                          Expanded(child: pages[_selectedIndex]),
                        ],
                      )
                    : pages[_selectedIndex],
                bottomNavigationBar: isWide
                    ? null
                    : NavigationBar(
                        selectedIndex: _selectedIndex,
                        onDestinationSelected: (i) =>
                            setState(() => _selectedIndex = i),
                        destinations: const [
                          NavigationDestination(
                            icon: Icon(Icons.dashboard_outlined),
                            selectedIcon: Icon(Icons.dashboard_rounded),
                            label: 'داشبورد',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.download_outlined),
                            selectedIcon: Icon(Icons.download_rounded),
                            label: 'مبداها',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.campaign_outlined),
                            selectedIcon: Icon(Icons.campaign_rounded),
                            label: 'مقصدها',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.tune_outlined),
                            selectedIcon: Icon(Icons.tune_rounded),
                            label: 'تنظیمات',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.cloud_outlined),
                            selectedIcon: Icon(Icons.cloud_done_rounded),
                            label: 'گیت‌هاب',
                          ),
                        ],
                      ),
              ),
            );
          },
        );
      },
    );
  }
}
