"""The logo for dark backgrounds: the dark purple parts (pole, base, checkers)
become light lavender, so no white tile is needed behind it.

    python brand/make_logo_on_dark.py   (from devloop/)
"""
import numpy as np
from PIL import Image

LIGHT = np.array([0xE4, 0xC4, 0xEE], np.float32)  # the palette's indigo-200

im = np.asarray(Image.open("brand/logo.png").convert("RGBA")).astype(np.float32)
rgb, alpha = im[..., :3], im[..., 3:]
peak = rgb.max(axis=2, keepdims=True)
# Purple peaks near 81 (#400351); yellow and orange are far above. Soft in between for the edges.
weight = np.clip((150 - peak) / (150 - 100), 0, 1)
out = rgb * (1 - weight) + LIGHT * weight
result = Image.fromarray(np.dstack([out, alpha]).astype(np.uint8), "RGBA")
result.save("brand/logo-on-dark.png")
for size, path in ((256, "app/src/assets/logo-on-dark.png"), (512, "site/src/assets/logo-on-dark.png")):
    result.resize((size, size), Image.LANCZOS).save(path)
back = Image.new("RGBA", result.size, (0x26, 0x02, 0x2F, 255))
back.alpha_composite(result)
back.convert("RGB").resize((256, 256), Image.LANCZOS).save("brand/logo-on-dark-preview.png")
print("ok")
