"""Crop the frames of chest.py to one common square and put them in the catalog.   python assets.py FRAMES"""
import glob, json, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
art = os.path.join(HERE, "..", "..", "App", "Assets.xcassets")
files = sorted(glob.glob(os.path.join(sys.argv[1], "*.png")))
frames = [Image.open(f).convert("RGBA") for f in files]
boxes = [f.getchannel("A").point(lambda a: 255 if a > 225 else 0).getbbox() for f in frames]
left, top = min(b[0] for b in boxes), min(b[1] for b in boxes)
right, low = max(b[2] for b in boxes), max(b[3] for b in boxes)
side = max(right - left, low - top) + 56
x, y = (left + right - side) // 2, low + 34 - side
for f, im in zip(files, frames):
    d = os.path.join(art, "Chest" + os.path.basename(f)[:2] + ".imageset"); os.makedirs(d, exist_ok=True)
    p = np.asarray(im.crop((x, y, x + side, y + side)).resize((720, 720), Image.Resampling.LANCZOS)).astype(float)
    # The soft shadow fades out before it reaches the edge of the picture
    u = np.minimum(np.arange(720), np.arange(720)[::-1]) / 60
    edge = np.clip(np.minimum(u[None, :], u[:, None]), 0, 1) ** 1.5
    shade = np.clip(1 - p[..., 3] / 225, 0, 1) * (p[..., :3].max(-1) < 12)
    p[..., 3] *= 1 - (shade > 0) * (1 - edge * np.clip(p[..., 3] / 40, 0, 1))
    Image.fromarray(p.round().astype("uint8")).save(os.path.join(d, "art.png"), optimize=True)
    json.dump({"images": [{"idiom": "universal", "filename": "art.png", "scale": "2x"}], "info": {"author": "xcode", "version": 1}, "properties": {"compression-type": "lossy"}}, open(os.path.join(d, "Contents.json"), "w"))
print(side, sum(os.path.getsize(p) for p in glob.glob(os.path.join(art, "Chest*", "art.png"))) // 1024, "KB")
