import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/conversation_controller.dart';
import '../state/settings_controller.dart';
import '../theme/app_theme.dart';

/// Everything the user can change at runtime, including the dark/light toggle.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _urlController;

  /// Sample rates offered in the dropdowns. Add more if your server needs them.
  static const List<int> _sampleRates = <int>[8000, 16000, 24000, 44100, 48000];

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(
      text: context.read<SettingsController>().serverUrl,
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          _Section(
            title: 'Appearance',
            children: <Widget>[
              SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: const Text('Dark mode'),
                subtitle: const Text('Use the dark colour scheme'),
                value: _isDark(context, settings.themeMode),
                onChanged: (bool value) => settings.setDarkMode(value),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Theme',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<ThemeMode>(
                      segments: const <ButtonSegment<ThemeMode>>[
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.system,
                          label: Text('System'),
                          icon: Icon(Icons.brightness_auto_outlined),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.light,
                          label: Text('Light'),
                          icon: Icon(Icons.light_mode_outlined),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.dark,
                          label: Text('Dark'),
                          icon: Icon(Icons.dark_mode_outlined),
                        ),
                      ],
                      selected: <ThemeMode>{settings.themeMode},
                      onSelectionChanged: (Set<ThemeMode> selection) =>
                          settings.setThemeMode(selection.first),
                      showSelectedIcon: false,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            title: 'Server',
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: TextField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'WebSocket URL',
                    hintText: 'ws://10.0.2.2:8080/ws',
                    prefixIcon: Icon(Icons.cloud_outlined),
                  ),
                  onSubmitted: settings.setServerUrl,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    TextButton(
                      onPressed: () async {
                        await settings.setServerUrl(_urlController.text);
                        if (!context.mounted) return;
                        await context.read<ConversationController>().stop();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Server URL saved')),
                        );
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.autorenew_rounded),
                title: const Text('Reconnect automatically'),
                subtitle: const Text('Retry if the connection drops'),
                value: settings.autoReconnect,
                onChanged: settings.setAutoReconnect,
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.play_circle_outline_rounded),
                title: const Text('Start on launch'),
                subtitle: const Text('Open the microphone as soon as the app opens'),
                value: settings.autoConnect,
                onChanged: settings.setAutoConnect,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            title: 'Audio',
            children: <Widget>[
              _SampleRateTile(
                icon: Icons.mic_none_rounded,
                title: 'Microphone sample rate',
                value: settings.micSampleRate,
                options: _sampleRates,
                onChanged: settings.setMicSampleRate,
              ),
              const Divider(height: 1),
              _SampleRateTile(
                icon: Icons.volume_up_outlined,
                title: 'Playback sample rate',
                subtitle: 'Used until the server states its own rate',
                value: settings.playbackSampleRate,
                options: _sampleRates,
                onChanged: settings.setPlaybackSampleRate,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            title: 'Conversation',
            children: <Widget>[
              SwitchListTile(
                secondary: const Icon(Icons.chat_bubble_outline_rounded),
                title: const Text('Show transcript'),
                value: settings.showTranscript,
                onChanged: settings.setShowTranscript,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.restart_alt_rounded),
                title: const Text('Reset to defaults'),
                onTap: () async {
                  await settings.resetToDefaults();
                  if (!context.mounted) return;
                  _urlController.text = settings.serverUrl;
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  bool _isDark(BuildContext context, ThemeMode mode) {
    switch (mode) {
      case ThemeMode.dark:
        return true;
      case ThemeMode.light:
        return false;
      case ThemeMode.system:
        return MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    }
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
          child: Text(
            title.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.surface(context),
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _SampleRateTile extends StatelessWidget {
  const _SampleRateTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final int value;
  final List<int> options;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: DropdownButton<int>(
        value: options.contains(value) ? value : options.first,
        underline: const SizedBox.shrink(),
        items: <DropdownMenuItem<int>>[
          for (final int rate in options)
            DropdownMenuItem<int>(
              value: rate,
              child: Text(_formatRate(rate)),
            ),
        ],
        onChanged: (int? selected) {
          if (selected != null) onChanged(selected);
        },
      ),
    );
  }

  static String _formatRate(int rate) => rate % 1000 == 0
      ? '${rate ~/ 1000} kHz'
      : '${(rate / 1000).toStringAsFixed(1)} kHz';
}
