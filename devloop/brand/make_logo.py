import sys
import numpy as np
from PIL import Image
from scipy import ndimage

src, out_dir = sys.argv[1], sys.argv[2]
im = np.asarray(Image.open(src).convert("RGB")).astype(np.float32)
peak = im.max(axis=2)
# Black background to transparent, with a soft edge (the purple parts peak around 80).
alpha = np.clip((peak - 28) / (60 - 28), 0, 1)

# Loose specks: keep only big connected shapes.
solid = alpha > 0.5
labels, count = ndimage.label(solid)
sizes = ndimage.sum(solid, labels, range(1, count + 1))
keep = np.zeros(count + 1, bool)
keep[1:] = sizes >= 3000
mask = keep[labels]
# Let the soft edge around kept shapes stay; drop everything else.
near = ndimage.binary_dilation(mask, iterations=3)
alpha = np.where(near, alpha, 0)
print("shapes kept:", int(keep.sum()), "of", count)

# Undo the blend with black on the edges so they do not look dark on light backgrounds.
safe = np.maximum(alpha, 1e-3)[..., None]
rgb = np.clip(im / safe, 0, 255)
rgba = np.dstack([rgb, alpha * 255]).astype(np.uint8)
img = Image.fromarray(rgba, "RGBA")
box = img.getbbox()
img = img.crop(box)
w, h = img.size
side = int(max(w, h) * 1.06)
canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
canvas.paste(img, ((side - w) // 2, (side - h) // 2), img)
canvas = canvas.resize((1024, 1024), Image.LANCZOS)
canvas.save(f"{out_dir}/logo.png")
# A preview on white and on dark, to look at.
for name, bg in (("white", (255, 255, 255, 255)), ("dark", (24, 24, 27, 255))):
    back = Image.new("RGBA", canvas.size, bg)
    back.alpha_composite(canvas)
    back.convert("RGB").resize((512, 512)).save(f"{out_dir}/preview-{name}.png")
print("ok", box)
