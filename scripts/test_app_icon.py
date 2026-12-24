"""应用图标静态回归：直接使用原图配色，且各资源位保持一致。"""

import hashlib
import unittest
from pathlib import Path

from PIL import Image, ImageChops


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "ico.png"
ICON_DIRS = (
    ROOT / "AppScope/resources/base/media",
    ROOT / "entry/src/main/resources/base/media",
)
START_ICON = ROOT / "entry/src/main/resources/base/media/startIcon.png"
SOURCE_SHA256 = "c923e98c8ba70c5ac7efb8c79a63041f63ba91c7a4f5da1b637598c9e26ec9fe"


def source_rgba() -> Image.Image:
    with Image.open(SOURCE) as image:
        return image.convert("RGBA")


class AppIconAssetsTest(unittest.TestCase):
    def test_supplied_original_is_unchanged(self) -> None:
        self.assertEqual(hashlib.sha256(SOURCE.read_bytes()).hexdigest(), SOURCE_SHA256)
        with Image.open(SOURCE) as image:
            self.assertEqual(image.size, (2048, 2048))
            self.assertEqual(image.mode, "RGB")
            self.assertEqual(image.getpixel((0, 0)), (255, 255, 255))

    def test_layered_icon_resources_reference_both_layers(self) -> None:
        expected = '{\n  "layered-image":\n  {\n    "background" : "$media:background",\n    "foreground" : "$media:foreground"\n  }\n}'
        for directory in ICON_DIRS:
            self.assertEqual((directory / "layered_image.json").read_text().strip(), expected)

    def test_both_resource_sets_are_identical(self) -> None:
        first, second = ICON_DIRS
        for name in ("background.png", "foreground.png"):
            self.assertEqual(
                hashlib.sha256((first / name).read_bytes()).hexdigest(),
                hashlib.sha256((second / name).read_bytes()).hexdigest(),
                name,
            )

    def test_background_is_the_unmodified_full_source_image(self) -> None:
        """背景必须与原图等比例缩小后的像素逐点一致，防止缩裁或改色。"""
        source = source_rgba()
        expected = source.resize((1024, 1024), Image.Resampling.LANCZOS)
        for directory in ICON_DIRS:
            with Image.open(directory / "background.png") as image:
                self.assertEqual(image.format, "PNG")
                self.assertEqual(image.mode, "RGBA")
                self.assertEqual(image.size, (1024, 1024))
                self.assertEqual(image.getchannel("A").getextrema(), (255, 255))
                self.assertIsNone(ImageChops.difference(image, expected).getbbox())
                # 原图的深色药丸标记、白底和白底上的淡色痕迹都必须保留。
                self.assertEqual(image.getpixel((0, 0)), (255, 255, 255, 255))
                self.assertLess(image.getpixel((512, 512))[0], 80)
                self.assertGreater(image.getpixel((990, 990))[0], 225)
                self.assertEqual(len(image.getcolors(1024 * 1024)), len(expected.getcolors(1024 * 1024)))

    def test_foreground_is_transparent_and_does_not_recolor_source(self) -> None:
        for directory in ICON_DIRS:
            with Image.open(directory / "foreground.png") as image:
                self.assertEqual(image.format, "PNG")
                self.assertEqual(image.mode, "RGBA")
                self.assertEqual(image.size, (1024, 1024))
                self.assertEqual(image.getchannel("A").getextrema(), (0, 0))

    def test_splash_icon_preserves_source_pixels_and_uses_rounded_mask(self) -> None:
        source = source_rgba()
        expected = source.resize((152, 152), Image.Resampling.LANCZOS)
        with Image.open(START_ICON) as image:
            self.assertEqual(image.format, "PNG")
            self.assertEqual(image.mode, "RGBA")
            self.assertEqual(image.size, (152, 152))
            self.assertIsNone(ImageChops.difference(image.convert("RGB"), expected.convert("RGB")).getbbox())
            alpha = image.getchannel("A")
            self.assertEqual(alpha.getextrema(), (0, 255))
            self.assertEqual(alpha.getpixel((0, 0)), 0)
            self.assertEqual(alpha.getpixel((151, 151)), 0)
            self.assertEqual(alpha.getpixel((76, 76)), 255)
            self.assertEqual(image.getpixel((76, 10))[:3], expected.getpixel((76, 10))[:3])


if __name__ == "__main__":
    unittest.main(verbosity=2)
