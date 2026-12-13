#!/usr/bin/env python3
"""Regenerate every app icon and store image from the source artwork.

Sources (edit these, then rerun):
  assets/icon/app_icon_launcher.png  square, transparent, logo already padded
  assets/icon/app_icon.png           logo trimmed to its edges (launch screen)
  assets/icon/headline_logo.png      logo with wordmark (Play feature graphic)

Usage (from the repo root):  python scripts/generate_icons.py
Needs Pillow:                pip install pillow
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
BG = (0xF4, 0xF2, 0xEE, 255)  # same cream as ic_launcher_background

PADDED = Image.open(ROOT / "assets/icon/app_icon_launcher.png").convert("RGBA")
LOGO = PADDED.crop(PADDED.getbbox())  # logo trimmed to its edges
TRIMMED = Image.open(ROOT / "assets/icon/app_icon.png").convert("RGBA")
HEADLINE = Image.open(ROOT / "assets/icon/headline_logo.png").convert("RGBA")

written = []


def fit(img, w, h):
    """Scale img to fit inside w x h, keeping its proportions."""
    s = min(w / img.width, h / img.height)
    return img.resize((max(1, round(img.width * s)), max(1, round(img.height * s))), Image.LANCZOS)


def logo_on(canvas, logo_frac, box=None):
    """Center the logo on canvas, its longer side logo_frac of box (default: canvas)."""
    x0, y0, x1, y1 = box or (0, 0, canvas.width, canvas.height)
    side = round((x1 - x0) * logo_frac)
    logo = fit(LOGO, side, side)
    canvas.alpha_composite(logo, (x0 + (x1 - x0 - logo.width) // 2, y0 + (y1 - y0 - logo.height) // 2))
    return canvas


def rounded(size, radius_frac, inset=0):
    """Transparent canvas with a cream rounded square."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    mask = Image.new("L", (size * 4, size * 4), 0)  # 4x supersampled edge
    r = round((size - 2 * inset) * radius_frac) * 4
    ImageDraw.Draw(mask).rounded_rectangle(
        (inset * 4, inset * 4, (size - inset) * 4 - 1, (size - inset) * 4 - 1), r, fill=255)
    fill = Image.new("RGBA", (size, size), BG)
    img.paste(fill, (0, 0), mask.resize((size, size), Image.LANCZOS))
    return img


def save(img, rel, opaque=False):
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    (img.convert("RGB") if opaque else img).save(path, optimize=True)
    written.append(rel)


def opaque_icon(size, logo_frac=0.70):
    """Full-bleed cream square; stores and iOS round the corners themselves."""
    return logo_on(Image.new("RGBA", (size, size), BG), logo_frac)


def legacy_android(size):
    return logo_on(rounded(size, 0.20, inset=round(size * 0.04)), 0.62)


def appiconset(folder, make, opaque):
    """Fill every image listed in an Xcode .appiconset Contents.json."""
    contents = json.loads((ROOT / folder / "Contents.json").read_text())
    done = {}
    for entry in contents["images"]:
        name = entry.get("filename")
        if not name or name in done:
            continue
        px = round(float(entry["size"].split("x")[0]) * float(entry.get("scale", "1x").rstrip("x")))
        done[name] = px
        save(make(px), f"{folder}/{name}", opaque=opaque)


def feature_graphic():
    """Play feature graphic (1024 x 500): logo, name and three key features."""
    from PIL import ImageFont

    w, h = 1024, 500
    ink, muted, accent = (0x11, 0x11, 0x11), (0x5E, 0x5A, 0x55), (0xE8, 0x47, 0x1C)
    img = Image.new("RGBA", (w, h), BG)
    d = ImageDraw.Draw(img)
    d.ellipse((40, 40, 460, 460), fill=(0xEC, 0xE9, 0xE3))
    logo = fit(TRIMMED, 400, 330)
    img.alpha_composite(logo, (250 - logo.width // 2, h // 2 - logo.height // 2 + 4))

    fonts = ROOT / "assets/fonts"
    title = ImageFont.truetype(str(fonts / "BarlowCondensed-ExtraBold.ttf"), 104)
    sub = ImageFont.truetype(str(fonts / "Barlow-SemiBold.ttf"), 30)
    x, y = 500, 128
    d.text((x, y), "WOD", font=title, fill=accent)
    d.text((x + d.textlength("WOD", font=title), y), "REPLOG", font=title, fill=ink)
    d.rectangle((x + 4, y + 128, x + 84, y + 136), fill=accent)
    for i, line in enumerate(FEATURE_LINES):
        yy = y + 168 + i * 42
        d.ellipse((x + 6, yy + 12, x + 16, yy + 22), fill=accent)
        d.text((x + 30, yy), line, font=sub, fill=muted)
    return img


# Key features on the feature graphic (one graphic serves every language).
FEATURE_LINES = ["Workout timer", "Video with live overlay", "Lift & PR tracking"]

DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}

# --- Android -----------------------------------------------------------------
for d, s in DENSITIES.items():
    # Android 8+: adaptive icon foreground (108dp canvas, inset 16% in ic_launcher.xml)
    save(PADDED.resize((round(108 * s),) * 2, Image.LANCZOS),
         f"android/app/src/main/res/drawable-{d}/ic_launcher_foreground.png")
    # Android 7 and older: plain launcher icon
    for base in ("android/app/src/main/res", "assets/AppIcons/android"):
        save(legacy_android(round(48 * s)), f"{base}/mipmap-{d}/ic_launcher.png")

# --- Store listings --------------------------------------------------------------
save(opaque_icon(512), "assets/AppIcons/playstore.png", opaque=True)   # Google Play icon
save(opaque_icon(1024), "assets/AppIcons/appstore.png", opaque=True)   # App Store icon

save(feature_graphic(), "assets/AppIcons/feature_graphic.png", opaque=True)  # Play

# --- iOS (Apple rejects icons with transparency) ---------------------------------
appiconset("ios/Runner/Assets.xcassets/AppIcon.appiconset", opaque_icon, opaque=True)
appiconset("assets/AppIcons/Assets.xcassets/AppIcon.appiconset", opaque_icon, opaque=True)
for name in ("LaunchImage", "LaunchLogo"):
    for suffix, scale in (("", 1), ("@2x", 2), ("@3x", 3)):
        w, h = 168 * scale, 185 * scale
        canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        logo = fit(TRIMMED, w, h)
        canvas.alpha_composite(logo, ((w - logo.width) // 2, (h - logo.height) // 2))
        save(canvas, f"ios/Runner/Assets.xcassets/{name}.imageset/{name}{suffix}.png")

# --- macOS (Apple template: 824/1024 rounded square with a 100px margin) ---------
def mac_icon(size):
    inset = round(size * 100 / 1024)
    return logo_on(rounded(size, 0.2237, inset=inset), 0.66, (inset, inset, size - inset, size - inset))

appiconset("macos/Runner/Assets.xcassets/AppIcon.appiconset", mac_icon, opaque=False)

# --- Web -------------------------------------------------------------------------
for s in (192, 512):
    save(logo_on(rounded(s, 0.20), 0.70), f"web/icons/Icon-{s}.png")
    save(opaque_icon(s, 0.56), f"web/icons/Icon-maskable-{s}.png")  # inside the 80% safe zone
save(logo_on(Image.new("RGBA", (32, 32), (0, 0, 0, 0)), 1.0), "web/favicon.png")

# --- Windows ---------------------------------------------------------------------
ico = logo_on(Image.new("RGBA", (256, 256), (0, 0, 0, 0)), 0.94)
ico_path = "windows/runner/resources/app_icon.ico"
ico.save(ROOT / ico_path, sizes=[(n, n) for n in (16, 24, 32, 48, 64, 128, 256)])
written.append(ico_path)

print(f"Wrote {len(written)} files:")
for rel in written:
    print("  " + rel)
