from pathlib import Path

import cv2
import numpy as np


ROOT = Path(__file__).resolve().parent
OUT = ROOT / "hortigang-teaser.mp4"
W, H, FPS = 1920, 1080, 30


def ease(t):
    return t * t * (3.0 - 2.0 * t)


def fit_cover(img, scale=1.0, pan_x=0.5, pan_y=0.5):
    ih, iw = img.shape[:2]
    base = max(W / iw, H / ih) * scale
    nw, nh = int(iw * base), int(ih * base)
    resized = cv2.resize(img, (nw, nh), interpolation=cv2.INTER_CUBIC)
    x = int((nw - W) * np.clip(pan_x, 0, 1))
    y = int((nh - H) * np.clip(pan_y, 0, 1))
    return resized[y:y + H, x:x + W].copy()


def text(frame, line, y, size=92, color=(255, 255, 255), thickness=5):
    font = cv2.FONT_HERSHEY_DUPLEX
    scale = size / 72
    (tw, th), _ = cv2.getTextSize(line, font, scale, thickness)
    x = (W - tw) // 2
    cv2.putText(frame, line, (x + 6, y + 6), font, scale, (20, 30, 25), thickness + 5, cv2.LINE_AA)
    cv2.putText(frame, line, (x, y), font, scale, color, thickness, cv2.LINE_AA)


def overlay_caption(frame, top, bottom=None):
    shade = np.zeros_like(frame)
    cv2.rectangle(shade, (0, 0), (W, 210 if bottom is None else 285), (0, 0, 0), -1)
    frame[:] = cv2.addWeighted(frame, 1.0, shade, 0.52, 0)
    text(frame, top, 115, 74, (80, 240, 255), 4)
    if bottom:
        text(frame, bottom, 220, 56, (255, 255, 255), 3)


def main():
    names = [
        "thumb-1-brawl.png",
        "thumb-3-hot-potato.png",
        "thumb-4-melon-soccer.png",
        "thumb-2-heroes.png",
        "thumb-1-brawl.png",
    ]
    images = [cv2.imread(str(ROOT / name), cv2.IMREAD_COLOR) for name in names]
    if any(img is None for img in images):
        raise RuntimeError("Uma ou mais thumbnails nao foram encontradas.")

    writer = cv2.VideoWriter(str(OUT), cv2.VideoWriter_fourcc(*"mp4v"), FPS, (W, H))
    if not writer.isOpened():
        raise RuntimeError("Nao foi possivel abrir o codificador MP4.")

    scenes = [
        (2.8, "A HORTA VIROU ARENA", None),
        (2.6, "BATATA QUENTE", "CORRA ANTES DO 3"),
        (2.6, "FUTEBOL DE MELANCIA", "DEFENDA. ATAQUE. MARQUE."),
        (3.0, "13 HEROIS", "QUAL VAI ENTRAR NA SUA GANGUE?"),
        (4.0, "HORTIGANG", "ENTRE NA BRIGA"),
    ]

    for idx, ((seconds, top, bottom), img) in enumerate(zip(scenes, images)):
        count = int(seconds * FPS)
        for i in range(count):
            t = i / max(1, count - 1)
            z = 1.0 + 0.075 * ease(t)
            px = 0.42 + 0.16 * t if idx % 2 == 0 else 0.58 - 0.16 * t
            frame = fit_cover(img, z, px, 0.5)
            overlay_caption(frame, top, bottom)

            fade_frames = 8
            alpha = min(1.0, (i + 1) / fade_frames, (count - i) / fade_frames)
            if alpha < 1.0:
                frame = (frame.astype(np.float32) * alpha).astype(np.uint8)
            writer.write(frame)

    writer.release()
    print(OUT)


if __name__ == "__main__":
    main()
