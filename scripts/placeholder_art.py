"""Draw the stand-ins for the Harmony product pictures.

The manufacturer's pictures are not in this repository: their redistribution rights are not
confirmed. Each stand-in has the file name and size of the picture it replaces, with a dot at
every key centre listed in app/input-editor/src/photos.rs. Needs Pillow.
"""

from pathlib import Path
import re

from PIL import Image, ImageDraw

APP = Path(__file__).resolve().parents[1] / "app"
OUT = APP / "gpui-ios/assets/products"
TV = APP / "tvos/TV/Assets.xcassets"
SCALE = 4
BODY, EDGE, KEY = (38, 48, 62, 255), (96, 116, 140, 255), (150, 170, 194, 255)
COLOURS = {"Red": (214, 69, 65, 255), "Green": (66, 160, 92, 255),
           "Yellow": (222, 178, 60, 255), "Blue": (66, 120, 206, 255)}


def draw(width, height, keys, radius):
    image = Image.new("RGBA", (width * SCALE, height * SCALE))
    pen = ImageDraw.Draw(image)
    pen.rounded_rectangle((SCALE, SCALE, (width - 1) * SCALE, (height - 1) * SCALE),
                          radius * SCALE, BODY, EDGE, 2 * SCALE)
    dot = width * 0.05
    for name, x, y in keys:
        pen.ellipse([v * SCALE for v in (x - dot, y - dot, x + dot, y + dot)],
                    COLOURS.get(name, KEY))
    return image.resize((width, height), Image.Resampling.LANCZOS)


def main():
    source = (APP / "input-editor/src/photos.rs").read_text("utf8")
    tables = {name: [(k, int(x), int(y)) for k, x, y in re.findall(r'\("(\w+)", (\d+), (\d+)\)', body)]
              for name, body in re.findall(r"const (\w+): &\[.*?= &\[(.*?)\n\];", source, re.S)}
    pictures = re.findall(r'"products/([\w-]+\.png)",\s*(\d+),\s*(\d+),\s*(\w+)', source)
    assert len(pictures) == 7, pictures
    for name, width, height, table in pictures:
        assert tables[table], table
        draw(int(width), int(height), tables[table], int(width) * 0.3).save(OUT / name, optimize=True)
    draw(280, 232, [], 70).save(OUT / "harmony-hub.png", optimize=True)
    for name in [*(p[0] for p in pictures), "harmony-hub.png"]:
        (TV / f"{Path(name).stem}.imageset" / name).write_bytes((OUT / name).read_bytes())


if __name__ == "__main__":
    main()
