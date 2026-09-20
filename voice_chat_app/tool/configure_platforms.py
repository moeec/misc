#!/usr/bin/env python3
"""Applies the Android and iOS settings the voice app needs.

Run via tool/setup.sh, or on its own after `flutter create`:

    python3 tool/configure_platforms.py

Every change is idempotent, so re-running it is harmless.
"""

from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

ANDROID_PERMISSIONS = [
    "android.permission.INTERNET",
    "android.permission.RECORD_AUDIO",
    "android.permission.MODIFY_AUDIO_SETTINGS",
    "android.permission.BLUETOOTH_CONNECT",
]

MIN_SDK = 23           # required by `record` and `flutter_pcm_sound`
IOS_DEPLOYMENT = "13.0"

MIC_USAGE_DESCRIPTION = (
    "This app needs the microphone so you can talk to the assistant."
)


def log(message: str) -> None:
    print(f"    {message}")


# --------------------------------------------------------------------------
# Android
# --------------------------------------------------------------------------

def patch_android_manifest() -> None:
    path = ROOT / "android/app/src/main/AndroidManifest.xml"
    if not path.exists():
        log("skipped AndroidManifest.xml (run `flutter create` first)")
        return

    text = path.read_text()

    missing = [p for p in ANDROID_PERMISSIONS if f'"{p}"' not in text]
    if missing:
        block = "\n".join(
            f'    <uses-permission android:name="{p}" />' for p in missing
        )
        text = text.replace("<manifest", "<manifest", 1)
        text = re.sub(r"(<manifest[^>]*>)", r"\1\n" + block, text, count=1)
        log(f"added permissions: {', '.join(p.split('.')[-1] for p in missing)}")

    # ws:// (as opposed to wss://) is cleartext, which Android blocks by
    # default. Fine for local development - drop this line for production.
    if "usesCleartextTraffic" not in text:
        text = re.sub(
            r"(<application\b)",
            r'\1\n        android:usesCleartextTraffic="true"',
            text,
            count=1,
        )
        log("enabled cleartext traffic (ws:// during development)")

    path.write_text(text)


def patch_android_gradle() -> None:
    candidates = [
        ROOT / "android/app/build.gradle.kts",
        ROOT / "android/app/build.gradle",
    ]
    path = next((p for p in candidates if p.exists()), None)
    if path is None:
        log("skipped build.gradle (run `flutter create` first)")
        return

    text = path.read_text()
    original = text

    # Replace `minSdk = flutter.minSdkVersion` / `minSdkVersion flutter.minSdkVersion`
    text = re.sub(
        r"minSdk(Version)?\s*=?\s*(flutter\.minSdkVersion|\d+)",
        f"minSdk = {MIN_SDK}" if path.suffix == ".kts" else f"minSdkVersion {MIN_SDK}",
        text,
        count=1,
    )

    if text != original:
        path.write_text(text)
        log(f"set minSdk to {MIN_SDK}")


# --------------------------------------------------------------------------
# iOS
# --------------------------------------------------------------------------

def patch_ios_info_plist() -> None:
    path = ROOT / "ios/Runner/Info.plist"
    if not path.exists():
        log("skipped Info.plist (run `flutter create` first)")
        return

    text = path.read_text()

    if "NSMicrophoneUsageDescription" not in text:
        entry = (
            "\t<key>NSMicrophoneUsageDescription</key>\n"
            f"\t<string>{MIC_USAGE_DESCRIPTION}</string>\n"
        )
        text = text.replace("</dict>\n</plist>", entry + "</dict>\n</plist>", 1)
        log("added NSMicrophoneUsageDescription")

    # Keeps the stream alive when the screen locks or the user switches apps.
    if "UIBackgroundModes" not in text:
        entry = (
            "\t<key>UIBackgroundModes</key>\n"
            "\t<array>\n"
            "\t\t<string>audio</string>\n"
            "\t</array>\n"
        )
        text = text.replace("</dict>\n</plist>", entry + "</dict>\n</plist>", 1)
        log("added background audio mode")

    # Allow ws:// to localhost during development. Remove for production, where
    # you should be using wss:// anyway.
    if "NSAppTransportSecurity" not in text:
        entry = (
            "\t<key>NSAppTransportSecurity</key>\n"
            "\t<dict>\n"
            "\t\t<key>NSAllowsLocalNetworking</key>\n"
            "\t\t<true/>\n"
            "\t</dict>\n"
        )
        text = text.replace("</dict>\n</plist>", entry + "</dict>\n</plist>", 1)
        log("allowed local networking (ws:// during development)")

    path.write_text(text)


def patch_ios_podfile() -> None:
    path = ROOT / "ios/Podfile"
    if not path.exists():
        log("skipped Podfile (run `flutter create` first)")
        return

    text = path.read_text()
    original = text

    text = re.sub(
        r"^#\s*platform :ios, '[\d.]+'",
        f"platform :ios, '{IOS_DEPLOYMENT}'",
        text,
        count=1,
        flags=re.MULTILINE,
    )
    text = re.sub(
        r"^platform :ios, '[\d.]+'",
        f"platform :ios, '{IOS_DEPLOYMENT}'",
        text,
        count=1,
        flags=re.MULTILINE,
    )

    if text != original:
        path.write_text(text)
        log(f"set iOS deployment target to {IOS_DEPLOYMENT}")


def main() -> int:
    print("Android:")
    patch_android_manifest()
    patch_android_gradle()
    print("iOS:")
    patch_ios_info_plist()
    patch_ios_podfile()
    return 0


if __name__ == "__main__":
    sys.exit(main())
