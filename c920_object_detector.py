#!/usr/bin/env python3
"""
c920_object_detector.py
-----------------------
Capture live video from a Logitech C920s Pro 1080p webcam and run real-time
object detection with Ultralytics YOLOv8. Bounding boxes and class labels are
drawn on each frame, shown in an OpenCV window, and written to a video file.

Usage:
    pip install ultralytics opencv-python numpy
    python3 c920_object_detector.py                 # defaults
    python3 c920_object_detector.py --model yolov8n.pt --device /dev/video0
    python3 c920_object_detector.py --no-display    # headless (record only)
    python3 c920_object_detector.py --confidence 0.5

Keys while the live window is open:
    q / ESC   quit
    s         save the current annotated frame to ./detections/frame_<n>.jpg
    p         pause / resume
"""

import argparse
import sys
import time
from datetime import datetime
from pathlib import Path

import cv2
import numpy as np


# ----------------------------- CLI parsing --------------------------------- #


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(
        description="Live object detection on a Logitech C920s Pro 1080p webcam."
    )
    p.add_argument(
        "--device",
        default="/dev/video0",
        help="V4L2 device path for the C920 (default: /dev/video0).",
    )
    p.add_argument(
        "--width", type=int, default=1920, help="Capture width (default: 1920)."
    )
    p.add_argument(
        "--height", type=int, default=1080, help="Capture height (default: 1080)."
    )
    p.add_argument(
        "--fps", type=int, default=30, help="Capture FPS (default: 30)."
    )
    p.add_argument(
        "--model",
        default="yolov8n.pt",
        help="Ultralytics model weights (default: yolov8n.pt — downloads on first use).",
    )
    p.add_argument(
        "--confidence",
        type=float,
        default=0.35,
        help="Minimum detection confidence 0..1 (default: 0.35).",
    )
    p.add_argument(
        "--iou", type=float, default=0.45, help="NMS IoU threshold (default: 0.45)."
    )
    p.add_argument(
        "--imgsz", type=int, default=640, help="Inference image size (default: 640)."
    )
    p.add_argument(
        "--out-dir",
        default="detections",
        help="Directory for saved frames and the output video (default: detections/).",
    )
    p.add_argument(
        "--no-display",
        action="store_true",
        help="Run headless: skip cv2.imshow (record only).",
    )
    p.add_argument(
        "--no-record",
        action="store_true",
        help="Skip writing the output video file.",
    )
    return p.parse_args()


# ----------------------------- model loader -------------------------------- #


def load_model(weights: str):
    """Import ultralytics lazily so a missing dep gives a clear error."""
    try:
        from ultralytics import YOLO  # type: ignore
    except ImportError as exc:
        print(
            "ERROR: ultralytics is not installed.\n"
            "       Install it with:  pip install ultralytics\n"
            f"       (original error: {exc})",
            file=sys.stderr,
        )
        sys.exit(1)
    print(f"[model] loading {weights} ...", flush=True)
    model = YOLO(weights)
    # Class names come straight from the model so we don't hard-code COCO labels.
    print(f"[model] ready — {len(model.names)} classes", flush=True)
    return model


# ----------------------------- camera setup -------------------------------- #


def open_camera(device: str, width: int, height: int, fps: int) -> cv2.VideoCapture:
    # OpenCV on Linux accepts a numeric index or a /dev/video* path.
    cap = cv2.VideoCapture(device, cv2.CAP_V4L2)
    if not cap.isOpened():
        print(f"ERROR: cannot open camera at {device}", file=sys.stderr)
        sys.exit(1)

    # MJPG at 1080p@30 is what the C920 negotiates best on Linux.
    cap.set(cv2.CAP_PROP_FOURCC, cv2.VideoWriter_fourcc(*"MJPG"))
    cap.set(cv2.CAP_PROP_FRAME_WIDTH, width)
    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, height)
    cap.set(cv2.CAP_PROP_FPS, fps)
    # Some UVC drivers buffer 3-4 frames by default; shrink that to reduce lag.
    cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)

    actual_w = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH))
    actual_h = int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT))
    actual_fps = cap.get(cv2.CAP_PROP_FPS)
    print(
        f"[camera] {device} opened at {actual_w}x{actual_h} @ {actual_fps:.1f} FPS",
        flush=True,
    )
    return cap


# ----------------------------- annotation ---------------------------------- #


def annotate(frame: np.ndarray, result, names) -> np.ndarray:
    """Draw boxes + labels from one YOL Results object onto `frame`."""
    boxes = result.boxes
    if boxes is None or len(boxes) == 0:
        return frame

    for box in boxes:
        x1, y1, x2, y2 = map(int, box.xyxy[0].tolist())
        conf = float(box.conf[0])
        cls = int(box.cls[0])
        label = f"{names[cls]} {conf:.2f}"

        # Colour-stable per class for nicer visuals.
        colour = tuple(int(c) for c in cv2.applyColorMap(
            np.array([[cls * 9 % 256]], dtype=np.uint8), cv2.COLORMAP_HSV
        )[0, 0])

        cv2.rectangle(frame, (x1, y1), (x2, y2), colour, 2)
        (tw, th), baseline = cv2.getTextSize(
            label, cv2.FONT_HERSHEY_SIMPLEX, 0.6, 2
        )
        cv2.rectangle(
            frame, (x1, max(0, y1 - th - baseline - 4)),
            (x1 + tw, y1), colour, -1,
        )
        cv2.putText(
            frame, label, (x1, y1 - baseline - 2),
            cv2.FONT_HERSHEY_SIMPLEX, 0.6, (255, 255, 255), 2,
        )
    return frame


# ----------------------------- main loop ----------------------------------- #


def main() -> int:
    args = parse_args()

    out_dir = Path(args.out_dir).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    model = load_model(args.model)
    cap = open_camera(args.device, args.width, args.height, args.fps)

    # Video writer at the camera's actual resolution.
    writer = None
    if not args.no_record:
        stamp = datetime.now().strftime("%Y%m%d_%H%M%S")
        out_path = out_dir / f"c920_detections_{stamp}.mp4"
        fourcc = cv2.VideoWriter_fourcc(*"mp4v")
        writer = cv2.VideoWriter(
            str(out_path), fourcc,
            max(1.0, cap.get(cv2.CAP_PROP_FPS) or args.fps),
            (
                int(cap.get(cv2.CAP_PROP_FRAME_WIDTH)),
                int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT)),
            ),
        )
        print(f"[video] writing to {out_path}", flush=True)

    window = "C920s Object Detector"
    if not args.no_display:
        cv2.namedWindow(window, cv2.WINDOW_NORMAL)
        cv2.resizeWindow(window, 1280, 720)

    paused = False
    saved = 0
    prev_t = time.time()
    fps_smooth = 0.0

    try:
        while True:
            if not paused:
                ok, frame = cap.read()
                if not ok:
                    print("[camera] frame grab failed — exiting", file=sys.stderr)
                    break

                # Run detection on this frame only (stream=False avoids state).
                results = model.predict(
                    source=frame,
                    conf=args.confidence,
                    iou=args.iou,
                    imgsz=args.imgsz,
                    verbose=False,
                )
                frame = annotate(frame, results[0], model.names)

                # FPS overlay.
                now = time.time()
                inst = 1.0 / max(1e-6, now - prev_t)
                fps_smooth = inst if fps_smooth == 0 else 0.9 * fps_smooth + 0.1 * inst
                prev_t = now
                cv2.putText(
                    frame, f"FPS: {fps_smooth:.1f}", (10, 30),
                    cv2.FONT_HERSHEY_SIMPLEX, 1.0, (0, 255, 0), 2,
                )

                if writer is not None:
                    writer.write(frame)

            if not args.no_display:
                cv2.imshow(window, frame)
                key = cv2.waitKey(1) & 0xFF
                if key in (ord("q"), 27):  # q or ESC
                    break
                if key == ord("p"):
                    paused = not paused
                if key == ord("s"):
                    fname = out_dir / f"frame_{int(time.time() * 1000)}.jpg"
                    cv2.imwrite(str(fname), frame)
                    saved += 1
                    print(f"[save] {fname}", flush=True)
            else:
                # Headless: also accept SIGINT cleanly and let CPU breathe.
                time.sleep(0.001)
    finally:
        cap.release()
        if writer is not None:
            writer.release()
        if not args.no_display:
            cv2.destroyAllWindows()
        print(f"[done] saved {saved} frame(s)", flush=True)

    return 0


if __name__ == "__main__":
    sys.exit(main())
