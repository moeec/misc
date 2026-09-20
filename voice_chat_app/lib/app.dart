import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config/app_config.dart';
import 'screens/home_screen.dart';
import 'screens/likes_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'state/conversation_controller.dart';
import 'state/settings_controller.dart';
import 'theme/app_theme.dart';
import 'widgets/app_bottom_nav.dart';

class VoiceChatApp extends StatelessWidget {
  const VoiceChatApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();

    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode, // <- the dark/light switch lives here
      home: const RootShell(),
    );
  }
}

/// ---------------------------------------------------------------------------
/// The four tabs
/// ---------------------------------------------------------------------------
/// Add a tab by adding one entry to BOTH lists below, in the same order.
const List<NavItem> _navItems = <NavItem>[
  NavItem(icon: Icons.home_outlined, label: 'Home'),
  NavItem(icon: Icons.search_rounded, label: 'Search'),
  NavItem(icon: Icons.favorite_border_rounded, label: 'Likes'),
  NavItem(icon: Icons.person_outline_rounded, label: 'Profile'),
];

const List<Widget> _screens = <Widget>[
  HomeScreen(),
  SearchScreen(),
  LikesScreen(),
  ProfileScreen(),
];

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Optionally jump straight into a conversation when the app opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.read<SettingsController>().autoConnect) {
        context.read<ConversationController>().start();
      }
    });
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_index == 0 ? AppConfig.appName : _navItems[_index].label),
        actions: <Widget>[
          IconButton(
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _index, children: _screens),
      ),
      bottomNavigationBar: AppBottomNav(
        items: _navItems,
        currentIndex: _index,
        onTap: (int i) => setState(() => _index = i),
      ),
    );
  }
}
