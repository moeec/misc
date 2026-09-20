# Reference voice server

A minimal WebSocket server that implements the app's protocol end to end.

```bash
pip install -r requirements.txt
python server.py                 # ws://0.0.0.0:8080/ws
python server.py --port 9000     # different port
```

Out of the box it detects when you stop talking and echoes your own audio back,
which is enough to confirm that capture, streaming and playback all work.

To make it actually useful, replace the three stub functions near the bottom of
`server.py`:

| Function | Replace with |
| --- | --- |
| `speech_to_text(pcm16, sample_rate)` | a streaming or batch STT API |
| `generate_reply(text)` | your AI model |
| `text_to_speech(reply, ...)` | a TTS API returning PCM16 |

Everything else - framing, turn detection, barge-in, pacing - stays the same.

## Connecting from a device

| Running on | Use |
| --- | --- |
| Android emulator | `ws://10.0.2.2:8080/ws` |
| iOS simulator | `ws://127.0.0.1:8080/ws` |
| Real phone on the same Wi-Fi | `ws://<your-computer-ip>:8080/ws` |
| Production | `wss://your-domain/ws` behind TLS |

Set the URL in the app under **Settings -> Server**.
