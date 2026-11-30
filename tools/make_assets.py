#!/usr/bin/env python3
"""Builds the asset catalogs from the approved artwork in ../design (outside this repo).
Run from anywhere: python3 tools/make_assets.py
Artwork © Lixin Yin, all rights reserved (not covered by the MIT licence)."""
import json, pathlib, random
from PIL import Image, ImageDraw, ImageFilter

root = pathlib.Path(__file__).resolve().parent.parent
design = root.parent / "design"
cat = root / "SleepMagic" / "Resources" / "Assets.xcassets"
wcat = root / "SleepMagicWidgets" / "Assets.xcassets"
INFO = {"author": "xcode", "version": 1}


def write_json(p, d):
    p.mkdir(parents=True, exist_ok=True)
    (p / "Contents.json").write_text(json.dumps(d, indent=2) + "\n")


def imageset(catalog, name, img, filename, fmt=None, **kw):
    d = catalog / f"{name}.imageset"
    d.mkdir(parents=True, exist_ok=True)
    for old in d.glob("*.*"):
        if old.name != "Contents.json":
            old.unlink()
    img.save(d / filename, format=fmt, **kw)
    write_json(d, {"images": [{"filename": filename, "idiom": "universal"}], "info": INFO})


def colorset(catalog, name, hexv):
    comp = {"color-space": "srgb", "components": {"red": f"0x{hexv[0:2]}", "green": f"0x{hexv[2:4]}",
                                                   "blue": f"0x{hexv[4:6]}", "alpha": "1.000"}}
    write_json(catalog / f"{name}.colorset", {"colors": [{"idiom": "universal", "color": comp}], "info": INFO})


def fit(img, max_side):
    img = img.copy()
    img.thumbnail((max_side, max_side), Image.LANCZOS)
    return img


def washi_tile(size=256, seed=11):
    """Soft paper grain with a few long fibres (procedural texture, tiles seamlessly enough at 7 % opacity)."""
    rnd = random.Random(seed)
    img = Image.new("L", (size, size), 0)
    px = img.load()
    for y in range(size):
        for x in range(size):
            px[x, y] = int(rnd.random() ** 3 * 120)
    d = ImageDraw.Draw(img)
    for _ in range(40):
        x, y = rnd.random() * size, rnd.random() * size
        pts = [(x, y)]
        for _ in range(6):
            x += rnd.uniform(-14, 14); y += rnd.uniform(-14, 14)
            pts.append((x, y))
        d.line(pts, fill=rnd.randint(120, 200), width=1)
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    return Image.merge("RGB", (img, img, img))


for c in (cat, wcat):
    c.mkdir(parents=True, exist_ok=True)
    write_json(c, {"info": INFO})

# App icon: the approved icon, opaque.
icon = Image.open(design / "icon_v2.png").convert("RGB").resize((1024, 1024), Image.LANCZOS)
d = cat / "AppIcon.appiconset"
d.mkdir(parents=True, exist_ok=True)
icon.save(d / "AppIcon.png", optimize=True)
write_json(d, {"images": [{"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}], "info": INFO})

imageset(cat, "TodayHero", Image.open(design / "today_hero_v1.png").convert("RGB"), "today_hero.jpg", "JPEG", quality=84, optimize=True)
imageset(cat, "WeeklyHero", Image.open(design / "weekly_hero_v2.png").convert("RGB"), "weekly_hero.jpg", "JPEG", quality=84, optimize=True)
poses = {"PoseSleep": "pose_sleep", "PoseWake": "pose_wake", "PoseStretch": "pose_stretch", "PoseTired": "pose_tired"}
for name, f in poses.items():
    im = Image.open(design / f"{f}.png").convert("RGBA")
    imageset(cat, name, fit(im, 400), f"{f}.png", optimize=True)
    imageset(wcat, name, fit(im, 220), f"{f}.png", optimize=True)
for name, f, side in [("SpotDeep", "spot_deep", 360), ("SpotREM", "spot_rem", 380), ("SpotSteps", "spot_steps", 480), ("SpotSun", "spot_sun", 340)]:
    imageset(cat, name, fit(Image.open(design / f"{f}.png").convert("RGBA"), side), f"{f}.png", optimize=True)
# Poses v2 (build 3): cleaned cutouts in ../design/poses_v2, @2x/@3x, 256-colour PNG to keep the app small.
POSES_V2 = {"PoseIdle": "idle", "PoseIdleBlink": "idle_blink", "PoseYawn": "yawn", "PoseWave": "wave",
            "PoseLantern": "lantern", "PoseRead": "read", "PoseTuck": "tuck", "PoseSunbathe": "sunbathe",
            "PoseWalk": "walk", "PoseTilt": "tilt", "PoseSuitcase": "suitcase", "PoseCheer": "cheer"}


def scaled_imageset(catalog, name, img, stem, sides=((2, 400), (3, 600))):
    d = catalog / f"{name}.imageset"
    d.mkdir(parents=True, exist_ok=True)
    for old in d.glob("*.*"):
        if old.name != "Contents.json":
            old.unlink()
    images = []
    for scale, side in sides:
        fn = f"{stem}@{scale}x.png"
        q = fit(img, side).quantize(256, method=Image.FASTOCTREE, dither=Image.FLOYDSTEINBERG)
        q.save(d / fn, optimize=True)
        images.append({"filename": fn, "idiom": "universal", "scale": f"{scale}x"})
    write_json(d, {"images": images, "info": INFO})


for name, f in POSES_V2.items():
    scaled_imageset(cat, name, Image.open(design / "poses_v2" / f"{f}.png").convert("RGBA"), f)
# Widget: night art uses the tucked-in pose.
scaled_imageset(wcat, "PoseTuck", Image.open(design / "poses_v2" / "tuck.png").convert("RGBA"), "tuck", ((2, 200), (3, 300)))

imageset(cat, "WashiTile", washi_tile(), "washi.png", optimize=True)
colorset(cat, "AccentColor", "F2C96B")
colorset(cat, "LaunchBackground", "16213D")
colorset(wcat, "AccentColor", "F2C96B")
colorset(wcat, "WidgetBackground", "16213D")
print("assets written")
