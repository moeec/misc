#!/usr/bin/env python3
"""Reference voice server for the Flutter app.

It implements the whole loop end to end so you can verify the app works before
plugging in real speech services:

    phone --(PCM16 over WebSocket)--> server
                                      |- detect when the user stopped talking
                                      |- [your speech-to-text goes here]
                                      |- [your AI model goes here]
                                      |- [your text-to-speech goes here]
    phone <--(PCM16 over WebSocket)-- server

Out of the box it simply echoes the utterance back, which proves the capture,
network and playback path. Replace the three functions marked `TODO` with calls
to whatever services you use and everything else stays the same.

    pip install -r requirements.txt
    python server.py                 # ws://0.0.0.0:8080/ws
"""

from __future__ import annotations

import argparse
import array
import asyncio
import json
import logging
import math
import time

import websockets
from websockets.asyncio.server import serve

log = logging.getLogger("voice-server")

# --- Tuning ---------------------------------------------------------------

SILENCE_RMS = 0.015        # below this a frame counts as silence
SILENCE_HANG_MS = 700      # silence this long ends the utterance
MIN_UTTERANCE_MS = 300     # ignore anything shorter (coughs, taps)
OUTGOING_CHUNK_MS = 20     # size of the audio frames we stream back


def rms(pcm16: bytes) -> float:
    """Loudness of a PCM16 frame, 0.0 - 1.0."""
    if len(pcm16) < 2:
        return 0.0
    samples = array.array("h")
    samples.frombytes(pcm16[: len(pcm16) // 2 * 2])
    total = sum((s / 32768.0) ** 2 for s in samples)
    return math.sqrt(total / len(samples))


class Session:
    """Per-connection state."""

    def __init__(self, ws) -> None:
        self.ws = ws
        self.sample_rate = 16000
        self.buffer = bytearray()
        self.speech_ms = 0.0
        self.silence_ms = 0.0
        self.response: asyncio.Task | None = None

    # -- incoming ----------------------------------------------------------

    async def on_control(self, raw: str) -> None:
        try:
            message = json.loads(raw)
        except json.JSONDecodeError:
            return

        kind = message.get("type")
        if kind == "start":
            self.sample_rate = int(message.get("sampleRate", self.sample_rate))
            log.info("session started at %d Hz", self.sample_rate)
            await self.send({"type": "ready"})
        elif kind == "interrupt":
            log.info("user interrupted")
            await self.cancel_response()
        elif kind == "stop":
            await self.cancel_response()

    async def on_audio(self, chunk: bytes) -> None:
        frame_ms = (len(chunk) / 2) / self.sample_rate * 1000

        if rms(chunk) >= SILENCE_RMS:
            self.silence_ms = 0.0
            self.speech_ms += frame_ms
            self.buffer.extend(chunk)
        else:
            self.silence_ms += frame_ms
            if self.speech_ms > 0:
                # Keep trailing silence so words are not clipped.
                self.buffer.extend(chunk)

        end_of_turn = (
            self.speech_ms >= MIN_UTTERANCE_MS
            and self.silence_ms >= SILENCE_HANG_MS
        )
        if end_of_turn and self.response is None:
            utterance = bytes(self.buffer)
            self.buffer.clear()
            self.speech_ms = 0.0
            self.silence_ms = 0.0
            self.response = asyncio.create_task(self.respond(utterance))

    # -- outgoing ----------------------------------------------------------

    async def respond(self, utterance: bytes) -> None:
        try:
            await self.send({"type": "status", "message": "Transcribing..."})
            text = await speech_to_text(utterance, self.sample_rate)
            await self.send(
                {"type": "transcript", "role": "user", "text": text, "final": True}
            )

            await self.send({"type": "status", "message": "Thinking..."})
            reply = await generate_reply(text)
            await self.send(
                {"type": "transcript", "role": "assistant", "text": reply, "final": True}
            )

            audio, out_rate = await text_to_speech(reply, utterance, self.sample_rate)

            await self.send({"type": "audio_start", "sampleRate": out_rate})
            chunk_bytes = int(out_rate * OUTGOING_CHUNK_MS / 1000) * 2
            started = time.monotonic()
            for index in range(0, len(audio), chunk_bytes):
                await self.ws.send(audio[index : index + chunk_bytes])
                # Pace the stream roughly in real time so the phone's jitter
                # buffer behaves the way it would with a real TTS engine.
                target = started + (index / chunk_bytes) * OUTGOING_CHUNK_MS / 1000
                delay = target - time.monotonic()
                if delay > 0:
                    await asyncio.sleep(delay)
            await self.send({"type": "audio_end"})
        except asyncio.CancelledError:
            log.info("response cancelled")
            raise
        except Exception as exc:  # noqa: BLE001 - report anything to the client
            log.exception("response failed")
            await self.send({"type": "error", "message": str(exc)})
        finally:
            self.response = None

    async def cancel_response(self) -> None:
        task = self.response
        self.response = None
        if task is not None and not task.done():
            task.cancel()
            try:
                await task
            except asyncio.CancelledError:
                pass

    async def send(self, message: dict) -> None:
        await self.ws.send(json.dumps(message))


# --------------------------------------------------------------------------
# Replace these three with real services
# --------------------------------------------------------------------------

async def speech_to_text(pcm16: bytes, sample_rate: int) -> str:
    """TODO: send `pcm16` to your speech-to-text provider and return the text."""
    seconds = len(pcm16) / 2 / sample_rate
    return f"(demo) {seconds:.1f} seconds of speech"


async def generate_reply(text: str) -> str:
    """TODO: send `text` to your AI model and return its reply."""
    return f"You said: {text}. Replace generate_reply() to wire in a model."


async def text_to_speech(
    reply: str, utterance: bytes, sample_rate: int
) -> tuple[bytes, int]:
    """TODO: synthesise `reply` and return (PCM16 bytes, sample rate).

    The demo echoes the user's own audio back so you can hear that the round
    trip works without signing up for anything.
    """
    return utterance, sample_rate


# --------------------------------------------------------------------------


async def handler(ws) -> None:
    session = Session(ws)
    peer = getattr(ws, "remote_address", None)
    log.info("client connected: %s", peer)
    try:
        async for message in ws:
            if isinstance(message, str):
                await session.on_control(message)
            else:
                await session.on_audio(message)
    except websockets.ConnectionClosed:
        pass
    finally:
        await session.cancel_response()
        log.info("client disconnected: %s", peer)


async def main() -> None:
    parser = argparse.ArgumentParser(description="Reference voice server")
    parser.add_argument("--host", default="0.0.0.0")
    parser.add_argument("--port", type=int, default=8080)
    args = parser.parse_args()

    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s  %(levelname)-7s %(message)s",
        datefmt="%H:%M:%S",
    )

    async with serve(handler, args.host, args.port, max_size=None):
        log.info("listening on ws://%s:%d/ws", args.host, args.port)
        await asyncio.Future()  # run forever


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass
