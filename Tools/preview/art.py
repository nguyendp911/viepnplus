"""python3 Tools/preview/art.py IN     crops the pictures of art.cjs into the asset catalogue and Tools/wake."""
import json, os, sys
import numpy as np
from PIL import Image

src = sys.argv[1]; root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../..")


def scaled(im, side):
    """Shrink with premultiplied colour, so edges keep no dark fringe."""
    return im.convert("RGBa").resize((side, side), Image.LANCZOS).convert("RGBA")


def asset(im, name):
    folder = os.path.join(root, "Shared/Art.xcassets", name + ".imageset"); os.makedirs(folder, exist_ok=True)
    im.save(os.path.join(folder, "pet.png"))
    with open(os.path.join(folder, "Contents.json"), "w") as f:
        json.dump(dict(images=[dict(idiom="universal", filename="pet.png", scale="3x")], info=dict(author="xcode", version=1)), f)


os.makedirs(os.path.join(root, "Tools/wake"), exist_ok=True)
for k in range(3):
    for i in range(6):
        im = Image.open(f"{src}/portrait-{k}-{i}.png").convert("RGBA")
        x0, y0, x1, y1 = Image.fromarray((np.array(im)[..., 3] > 8).astype(np.uint8) * 255).getbbox()
        assert min(x0, y0) > 0 and max(x1, y1) < im.width, ("cut off", k, i)
        side = int(max(x1 - x0, y1 - y0) * 1.06); x, y = (x0 + x1 - side) // 2, (y0 + y1 - side) // 2
        asset(scaled(im.crop((x, y, x + side, y + side)), 300), f"Pal3D{k}_{i}")
    for i in range(10): asset(scaled(Image.open(f"{src}/step-{k}-{i}.png").convert("RGBA"), 192), f"PawStep{k}_{i}")
    for i in range(60): Image.open(f"{src}/wake-{k}-{i}.png").save(os.path.join(root, f"Tools/wake/{k}-{i:02}.webp"), quality=88, method=4)
