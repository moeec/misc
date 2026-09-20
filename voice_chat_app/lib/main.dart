import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'state/conversation_controller.dart';
import 'state/settings_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Settings are loaded before the first frame so the app never flashes the
  // wrong theme on launch.
  final SettingsController settings = SettingsController();
  await settings.load();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsController>.value(value: settings),
        ChangeNotifierProvider<ConversationController>(
          create: (_) => ConversationController(settings: settings),
        ),
      ],
      child: const VoiceChatApp(),
    ),
  );
}
