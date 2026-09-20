# Voice Chat — Flutter

A small, deliberately simple Flutter app for **real-time voice conversation**.
You talk, your voice streams to a server as it is captured, the server streams
speech back, and the phone plays it while you are still listening — so it feels
like a conversation rather than a walkie-talkie.

Runs on **iOS and Android** from one codebase.

---

## The loop

```
  you speak
      |
      v
  microphone  ──►  PCM16 frames (20–100 ms each)
                        |
                        v
                  WebSocket (one persistent connection)
                        |
                        v
                     server ──► speech-to-text ──► AI model ──► text-to-speech
                        |
                        v
                  WebSocket (same connection, binary frames)
                        |
                        v
                 jitter buffer ──►  speaker
```

Every stage runs at the same time. The app never waits for a whole sentence
before sending it, and it starts playing the reply after ~120 ms of audio has
arrived instead of waiting for the whole file.

**Barge-in** is built in: if you start talking while the assistant is speaking,
the queued audio is dropped and the server is told to stop.

---

## Getting started

```bash
# 1. Generate the android/ and ios/ folders and apply the native config
./tool/setup.sh

# 2. Start the reference server (in another terminal)
cd server
pip install -r requirements.txt
python server.py

# 3. Run the app
flutter run
```

`tool/setup.sh` runs `flutter create` and then patches the microphone
permission, background-audio mode, cleartext networking and minimum SDK
versions for you. It is safe to re-run.

Then open **Settings → Server** in the app and point it at your machine:

| Running on | URL |
| --- | --- |
| Android emulator | `ws://10.0.2.2:8080/ws` |
| iOS simulator | `ws://127.0.0.1:8080/ws` |
| Real device | `ws://<your-computer-ip>:8080/ws` |
| Production | `wss://your-domain/ws` |

---

## The screens

Four tabs in a floating rounded navigation bar — **Home, Search, Likes,
Profile** — plus a settings button in the top right of every screen.

- **Home** — the mic button, live transcript, and a ring that pulses with your
  voice so you can see the audio is getting through.
- **Search** — filters everything said in the session.
- **Likes** — lines you tapped the heart on.
- **Profile** — session stats and shortcuts.
- **Settings** — **dark / light / system theme**, server URL, sample rates,
  auto-reconnect and auto-start. Everything is saved to disk.

---

## Where to edit things

| I want to… | Open |
| --- | --- |
| Change the server URL, colours, sample rates, buffer size | `lib/config/app_config.dart` |
| Restyle light/dark themes | `lib/theme/app_theme.dart` |
| Add/remove/rename a tab | `lib/app.dart` (two lists at the top) |
| Change the navigation bar's look | `lib/widgets/app_bottom_nav.dart` |
| Add a setting | `lib/state/settings_controller.dart` + `lib/screens/settings_screen.dart` |
| Change the conversation logic | `lib/state/conversation_controller.dart` |
| Swap WebSocket for WebRTC | `lib/services/voice_transport.dart` |
| Change the wire protocol | `lib/services/websocket_transport.dart` + `server/server.py` |

`AppConfig` is the file to read first — nearly every knob is there, and each one
can also be changed at runtime from Settings.

---

## Project layout

```
lib/
  main.dart                      app entry point
  app.dart                       MaterialApp, theme mode, the four tabs
  config/app_config.dart         ← every default worth changing
  theme/app_theme.dart           light + dark themes from one seed colour
  state/
    settings_controller.dart     persisted preferences (incl. dark mode)
    conversation_controller.dart the mic → socket → speaker loop
    chat_message.dart            one transcript line
  services/
    voice_transport.dart         transport interface + event types
    websocket_transport.dart     WebSocket implementation of it
    audio_capture.dart           microphone → PCM16 stream
    audio_playback.dart          PCM16 stream → speaker, with jitter buffer
  screens/                       home, search, likes, profile, settings
  widgets/                       nav bar, mic button, message bubble
server/
  server.py                      runnable reference server (stub STT/AI/TTS)
tool/
  setup.sh                       one-time project setup
  configure_platforms.py         native permission/config patches
```

---

## Wire protocol

All text frames are JSON; all binary frames are raw little-endian mono PCM16.

**Phone → server**

```jsonc
{"type":"start","format":"pcm16","sampleRate":16000,"channels":1}
<binary>                                  // microphone audio, continuously
{"type":"interrupt"}                      // user talked over the reply
{"type":"stop"}
```

**Server → phone**

```jsonc
{"type":"ready"}
{"type":"status","message":"Thinking..."}
{"type":"transcript","role":"user","text":"hello","final":false}
{"type":"audio_start","sampleRate":24000}
<binary>                                  // synthesised speech, continuously
{"type":"audio_end"}
{"type":"error","message":"..."}
```

Unknown message types are ignored on both ends, so you can add your own without
breaking older clients.

---

## Using WebRTC instead

WebSocket is the simplest thing that works and is usually good enough (roughly
100–300 ms of added latency on a decent network). WebRTC buys you adaptive
bitrate, packet-loss concealment and built-in echo cancellation, at the cost of
needing signalling and TURN servers.

Because the app only talks to the `VoiceTransport` interface, switching is
contained:

1. Add `flutter_webrtc` to `pubspec.yaml`.
2. Write `lib/services/webrtc_transport.dart` implementing `VoiceTransport`,
   emitting the same `TransportEvent`s.
3. Return it from `_createTransport()` in `conversation_controller.dart`.

Nothing in the UI changes.

---

## Packages used

| Package | Why |
| --- | --- |
| [`record`](https://pub.dev/packages/record) | microphone as a PCM16 stream, with echo cancellation |
| [`flutter_pcm_sound`](https://pub.dev/packages/flutter_pcm_sound) | plays a continuous PCM stream with no file round-trip |
| [`web_socket_channel`](https://pub.dev/packages/web_socket_channel) | the persistent connection |
| [`permission_handler`](https://pub.dev/packages/permission_handler) | sends the user to OS settings if the mic was blocked |
| [`shared_preferences`](https://pub.dev/packages/shared_preferences) | saves settings |
| [`provider`](https://pub.dev/packages/provider) | state management |

## Notes for production

- Use `wss://` and remove the cleartext exceptions that `tool/setup.sh` adds
  (`android:usesCleartextTraffic` and `NSAllowsLocalNetworking`).
- Echo cancellation is enabled on capture, but on a phone at full speaker volume
  you may still need server-side AEC or a headset.
- iOS suspends the microphone when the app is backgrounded unless the audio
  background mode is set — the setup script adds it.
- Both `record` and `flutter_pcm_sound` configure the iOS audio session. If
  playback ever comes out of the earpiece instead of the speaker, that is the
  place to look.

## Tests

```bash
flutter test
```

Covers the navigation bar and the persistence of the dark-mode setting.
