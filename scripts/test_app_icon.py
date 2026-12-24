#!/usr/bin/env python3
"""Asset-level regression checks for the HarmonyOS layered app icon."""

import json
import math
import unittest
from pathlib import Path

from PIL import Image

import generate_app_icon as icon


ROOT = Path(__file__).resolve().parents[1]


def relative_luminance(rgb: tuple[int, int, int]) -> float:
    def linear(channel: int) -> float:
        value = channel / 255.0
        return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4

    red, green, blue = (linear(channel) for channel in rgb)
    return 0.2126 * red + 0.7152 * green + 0.0722 * blue


class AppIconAssetsTest(unittest.TestCase):
    def assert_png(self, path: Path, mode: str, size: tuple[int, int]) -> Image.Image:
        self.assertTrue(path.is_file(), f"missing icon resource: {path}")
        with Image.open(path) as opened:
            self.assertEqual(opened.format, "PNG")
            self.assertEqual(opened.mode, mode)
            self.assertEqual(opened.size, size)
            opened.load()
            return opened.copy()

    def test_both_resource_sets_ship_the_same_layered_icon(self) -> None:
        canonical = {}
        for directory in icon.ICON_DIRS:
            descriptor = directory / "layered_image.json"
            data = json.loads(descriptor.read_text(encoding="utf-8"))
            self.assertEqual(
                data,
                {
                    "layered-image": {
                        "background": "$media:background",
                        "foreground": "$media:foreground",
                    }
                },
            )
            for layer in ("background", "foreground"):
                path = directory / f"{layer}.png"
                self.assert_png(path, "RGBA", (1024, 1024))
                payload = path.read_bytes()
                canonical.setdefault(layer, payload)
                self.assertEqual(payload, canonical[layer], f"resource drift: {path}")

    def test_background_is_solid_deep_lake_without_transparency(self) -> None:
        for directory in icon.ICON_DIRS:
            background = self.assert_png(directory / "background.png", "RGBA", (1024, 1024))
            self.assertEqual(background.getchannel("A").getextrema(), (255, 255))
            self.assertEqual(background.getcolors(maxcolors=2), [(1024 * 1024, icon.DEEP_LAKE)])

    def test_foreground_is_transparent_and_centers_the_supplied_mark(self) -> None:
        foreground = self.assert_png(icon.ICON_DIRS[0] / "foreground.png", "RGBA", (1024, 1024))
        alpha = foreground.getchannel("A")
        self.assertEqual(alpha.getextrema(), (0, 255))
        self.assertEqual(alpha.getpixel((0, 0)), 0)
        self.assertEqual(alpha.getpixel((1023, 1023)), 0)
        self.assertEqual(alpha.getpixel((0, 600)), 0)
        # The cut-out interior of the capsule must remain transparent, too.
        self.assertEqual(alpha.getpixel((470, 350)), 0)
        self.assertEqual(alpha.getpixel((512, 180)), 255)
        self.assertEqual(alpha.getpixel((512, 220)), 0)
        self.assertEqual(alpha.getpixel((512, 512)), 255)

        left, top, right, bottom = alpha.getbbox()
        self.assertEqual(right - left, icon.GLYPH_WIDTH)
        self.assertEqual(bottom - top, icon.GLYPH_HEIGHT)
        self.assertEqual((left, top), (326, 162))
        self.assertEqual((1024 - right, 1024 - bottom), (326, 162))
        self.assertGreaterEqual(min(left, top), 160, "mark enters the icon mask risk zone")

        # Every visible pixel carries the same warm ivory; alpha supplies edges.
        colors = {
            color[:3]
            for _, color in foreground.getcolors(maxcolors=1024 * 1024)
            if color[3] > 0
        }
        self.assertEqual(colors, {icon.WARM_IVORY[:3]})

    def test_icon_mark_has_high_contrast(self) -> None:
        lighter = relative_luminance(icon.WARM_IVORY[:3])
        darker = relative_luminance(icon.DEEP_LAKE[:3])
        ratio = (lighter + 0.05) / (darker + 0.05)
        self.assertGreaterEqual(ratio, 7.0)
        self.assertTrue(math.isclose(ratio, 10.92, abs_tol=0.15))

    def test_splash_icon_uses_the_same_brand_mark_and_tile(self) -> None:
        splash = self.assert_png(icon.START_ICON, "RGBA", (152, 152))
        alpha = splash.getchannel("A")
        self.assertEqual(alpha.getextrema(), (0, 255))
        self.assertEqual(alpha.getpixel((0, 0)), 0)
        self.assertEqual(alpha.getpixel((151, 151)), 0)
        self.assertEqual(splash.getpixel((10, 76)), icon.DEEP_LAKE)
        self.assertEqual(splash.getpixel((76, 76)), icon.WARM_IVORY)
        self.assertGreater(len(splash.getcolors(maxcolors=1024)), 2, "expected antialiased edges")

    def test_master_alpha_has_no_source_background_or_watermark(self) -> None:
        mark = self.assert_png(icon.MASTER, "RGBA", (680, 1277))
        alpha = mark.getchannel("A")
        self.assertEqual(alpha.getextrema(), (0, 255))
        self.assertEqual(alpha.getpixel((0, 0)), 0)
        # The extracted master ends above the source watermark.
        self.assertEqual(mark.getbbox(), (0, 0, 680, 1277))


if __name__ == "__main__":
    unittest.main(verbosity=2)
