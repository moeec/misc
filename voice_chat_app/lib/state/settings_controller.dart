import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';

/// Holds every user-adjustable preference and persists it to disk.
///
/// Add a new setting in three steps:
///   1. add a private field + public getter,
///   2. read it in [load],
///   3. add a setter that writes to SharedPreferences and calls notifyListeners.
class SettingsController extends ChangeNotifier {
  static const _kThemeMode = 'theme_mode';
  static const _kServerUrl = 'server_url';
  static const _kMicSampleRate = 'mic_sample_rate';
  static const _kPlaybackSampleRate = 'playback_sample_rate';
  static const _kAutoConnect = 'auto_connect';
  static const _kShowTranscript = 'show_transcript';
  static const _kAutoReconnect = 'auto_reconnect';

  SharedPreferences? _prefs;

  ThemeMode _themeMode = ThemeMode.system;
  String _serverUrl = AppConfig.defaultServerUrl;
  int _micSampleRate = AppConfig.defaultMicSampleRate;
  int _playbackSampleRate = AppConfig.defaultPlaybackSampleRate;
  bool _autoConnect = AppConfig.defaultAutoConnect;
  bool _showTranscript = AppConfig.defaultShowTranscript;
  bool _autoReconnect = AppConfig.defaultAutoReconnect;

  ThemeMode get themeMode => _themeMode;
  String get serverUrl => _serverUrl;
  int get micSampleRate => _micSampleRate;
  int get playbackSampleRate => _playbackSampleRate;
  bool get autoConnect => _autoConnect;
  bool get showTranscript => _showTranscript;
  bool get autoReconnect => _autoReconnect;

  /// Reads the saved preferences. Call once, before `runApp`.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;

    final themeIndex = prefs.getInt(_kThemeMode);
    if (themeIndex != null &&
        themeIndex >= 0 &&
        themeIndex < ThemeMode.values.length) {
      _themeMode = ThemeMode.values[themeIndex];
    }
    _serverUrl = prefs.getString(_kServerUrl) ?? _serverUrl;
    _micSampleRate = prefs.getInt(_kMicSampleRate) ?? _micSampleRate;
    _playbackSampleRate =
        prefs.getInt(_kPlaybackSampleRate) ?? _playbackSampleRate;
    _autoConnect = prefs.getBool(_kAutoConnect) ?? _autoConnect;
    _showTranscript = prefs.getBool(_kShowTranscript) ?? _showTranscript;
    _autoReconnect = prefs.getBool(_kAutoReconnect) ?? _autoReconnect;

    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
    await _prefs?.setInt(_kThemeMode, mode.index);
  }

  /// Convenience for a single dark-mode switch.
  Future<void> setDarkMode(bool enabled) =>
      setThemeMode(enabled ? ThemeMode.dark : ThemeMode.light);

  Future<void> setServerUrl(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty || trimmed == _serverUrl) return;
    _serverUrl = trimmed;
    notifyListeners();
    await _prefs?.setString(_kServerUrl, trimmed);
  }

  Future<void> setMicSampleRate(int rate) async {
    if (rate == _micSampleRate) return;
    _micSampleRate = rate;
    notifyListeners();
    await _prefs?.setInt(_kMicSampleRate, rate);
  }

  Future<void> setPlaybackSampleRate(int rate) async {
    if (rate == _playbackSampleRate) return;
    _playbackSampleRate = rate;
    notifyListeners();
    await _prefs?.setInt(_kPlaybackSampleRate, rate);
  }

  Future<void> setAutoConnect(bool value) async {
    if (value == _autoConnect) return;
    _autoConnect = value;
    notifyListeners();
    await _prefs?.setBool(_kAutoConnect, value);
  }

  Future<void> setShowTranscript(bool value) async {
    if (value == _showTranscript) return;
    _showTranscript = value;
    notifyListeners();
    await _prefs?.setBool(_kShowTranscript, value);
  }

  Future<void> setAutoReconnect(bool value) async {
    if (value == _autoReconnect) return;
    _autoReconnect = value;
    notifyListeners();
    await _prefs?.setBool(_kAutoReconnect, value);
  }

  /// Restores every setting to the values in `AppConfig`.
  Future<void> resetToDefaults() async {
    _themeMode = ThemeMode.system;
    _serverUrl = AppConfig.defaultServerUrl;
    _micSampleRate = AppConfig.defaultMicSampleRate;
    _playbackSampleRate = AppConfig.defaultPlaybackSampleRate;
    _autoConnect = AppConfig.defaultAutoConnect;
    _showTranscript = AppConfig.defaultShowTranscript;
    _autoReconnect = AppConfig.defaultAutoReconnect;
    notifyListeners();
    await _prefs?.clear();
  }
}
