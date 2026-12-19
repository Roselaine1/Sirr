#!/usr/bin/env python3
"""Turns picture PNGs into the textures Sirr draws on its cards: each SRC_DIR/<key>.png is
centre-cropped to a square, resized (Lanczos) to 512x512 for a scene (its key listed in --scenes)
or 256x256 for a word picture, and saved as OUT_DIR/<key>.tga (24-bit, uncompressed: power-of-two
sizes the game loads as they are). Language modules call it through $SIRR_CORE.

    python3 tools/make_textures.py SRC_DIR OUT_DIR --scenes cafe,market,...

Prints one line per file. Exits non-zero if a PNG can't be read.
"""
import argparse, os, sys
from PIL import Image

SCENE, WORD = 512, 256


def square(img):
    w, h = img.size
    side = min(w, h)
    left, top = (w - side) // 2, (h - side) // 2
    return img.crop((left, top, left + side, top + side))


def convert(src, out, size):
    with Image.open(src) as img:
        img.load()
        rgb = _flatten(img.convert("RGBA"))
    rgb = square(rgb).resize((size, size), Image.LANCZOS)
    rgb.save(out, format="TGA", compression=None)


def _flatten(img):
    """A PNG with transparency, on the cards' paper colour (the game would show it black)."""
    paper = Image.new("RGB", img.size, (250, 240, 217))
    paper.paste(img, mask=img.split()[3])
    return paper


def main(argv=None):
    ap = argparse.ArgumentParser(description="Sirr's picture textures")
    ap.add_argument("src")
    ap.add_argument("out")
    ap.add_argument("--scenes", default="", help="comma-separated keys made 512x512 (the rest 256x256)")
    a = ap.parse_args(argv)
    scenes = {k.strip() for k in a.scenes.split(",") if k.strip()}
    os.makedirs(a.out, exist_ok=True)
    bad = 0
    names = sorted(f for f in os.listdir(a.src) if f.lower().endswith(".png"))
    for name in names:
        key = name[:-4]
        size = SCENE if key in scenes else WORD
        dest = os.path.join(a.out, key + ".tga")
        try:
            convert(os.path.join(a.src, name), dest, size)
        except Exception as e:  # unreadable or broken PNG
            print("%s: can't read it (%s)" % (name, e))
            bad += 1
            continue
        print("%s -> %s (%dx%d%s)" % (name, dest, size, size, ", scene" if size == SCENE else ""))
    missing = sorted(scenes - {n[:-4] for n in names})
    for key in missing:
        print("%s: listed in --scenes but there's no %s.png" % (key, key))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
