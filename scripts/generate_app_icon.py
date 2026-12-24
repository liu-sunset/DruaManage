#!/usr/bin/env python3
"""Build the layered HarmonyOS app icon and splash icon from the approved mark.

The mark in design/app-icon/capsule-mark.png is the alpha silhouette isolated
from the supplied root artwork (ico.png), with its background and watermark
removed. Layered icons follow the HarmonyOS resource guidance: a transparent
foreground, a solid fully opaque background, and no pre-applied rounded mask.
"""

from pathlib import Path

from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parents[1]
MASTER = ROOT / "design" / "app-icon" / "capsule-mark.png"

ICON_SIZE = 1024
GLYPH_WIDTH = 372
GLYPH_HEIGHT = 700

# 深湖蓝作底，暖象牙作胶囊标记；纯色背景由系统负责圆角遮罩。
DEEP_LAKE = (23, 59, 75, 255)
WARM_IVORY = (248, 245, 235, 255)

START_ICON_SIZE = 152
START_ICON_HEIGHT = 104
START_ICON_RADIUS = 34

ICON_DIRS = (
    ROOT / "AppScope" / "resources" / "base" / "media",
    ROOT / "entry" / "src" / "main" / "resources" / "base" / "media",
)
START_ICON = ROOT / "entry" / "src" / "main" / "resources" / "base" / "media" / "startIcon.png"


def mark_alpha() -> Image.Image:
    """Return the cleaned source silhouette as a one-channel mask."""
    with Image.open(MASTER) as mark:
        return mark.convert("RGBA").getchannel("A")


def make_glyph_layer() -> Image.Image:
    """Center the supplied capsule mark on a transparent 1024px foreground."""
    mask = mark_alpha().resize((GLYPH_WIDTH, GLYPH_HEIGHT), Image.Resampling.LANCZOS)
    ink = Image.new("RGBA", mask.size, WARM_IVORY)
    ink.putalpha(mask)

    foreground = Image.new("RGBA", (ICON_SIZE, ICON_SIZE), (0, 0, 0, 0))
    offset = ((ICON_SIZE - GLYPH_WIDTH) // 2, (ICON_SIZE - GLYPH_HEIGHT) // 2)
    foreground.alpha_composite(ink, offset)
    return foreground


def make_background() -> Image.Image:
    """Return a solid RGBA background with alpha 255 on every pixel."""
    return Image.new("RGBA", (ICON_SIZE, ICON_SIZE), DEEP_LAKE)


def make_start_icon() -> Image.Image:
    """Compose the launch icon as a small rounded tile inside its 152px canvas."""
    # Supersampling keeps the icon's own corners smooth in the splash window.
    scale = 8
    large = Image.new("L", (START_ICON_SIZE * scale, START_ICON_SIZE * scale), 0)
    ImageDraw.Draw(large).rounded_rectangle(
        (0, 0, START_ICON_SIZE * scale - 1, START_ICON_SIZE * scale - 1),
        radius=START_ICON_RADIUS * scale,
        fill=255,
    )
    rounded = large.resize((START_ICON_SIZE, START_ICON_SIZE), Image.Resampling.LANCZOS)

    tile = Image.new("RGBA", (START_ICON_SIZE, START_ICON_SIZE), DEEP_LAKE)
    tile.putalpha(rounded)

    width = round(GLYPH_WIDTH * START_ICON_HEIGHT / GLYPH_HEIGHT)
    mask = mark_alpha().resize((width, START_ICON_HEIGHT), Image.Resampling.LANCZOS)
    ink = Image.new("RGBA", mask.size, WARM_IVORY)
    ink.putalpha(mask)
    tile.alpha_composite(
        ink,
        ((START_ICON_SIZE - width) // 2, (START_ICON_SIZE - START_ICON_HEIGHT) // 2),
    )
    return tile


def main() -> None:
    background = make_background()
    foreground = make_glyph_layer()
    for directory in ICON_DIRS:
        if not directory.is_dir():
            raise FileNotFoundError(f"Missing HarmonyOS resource directory: {directory}")
        background.save(directory / "background.png", format="PNG", optimize=True)
        foreground.save(directory / "foreground.png", format="PNG", optimize=True)

    make_start_icon().save(START_ICON, format="PNG", optimize=True)

    print(
        "Generated layered icons (deep lake #173B4B, warm ivory #F8F5EB, "
        f"mark {GLYPH_WIDTH}x{GLYPH_HEIGHT}) and {START_ICON_SIZE}px launch icon."
    )


if __name__ == "__main__":
    main()
