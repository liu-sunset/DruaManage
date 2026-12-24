"""把根目录用户提供的 ico.png 直接生成为 HarmonyOS 图标资源。

只做必要的尺寸适配和系统遮罩形状处理，不裁剪、不描边、不调整配色。
"""

from pathlib import Path

from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "ico.png"
ICON_DIRS = (
    ROOT / "AppScope/resources/base/media",
    ROOT / "entry/src/main/resources/base/media",
)
START_ICON = ROOT / "entry/src/main/resources/base/media/startIcon.png"

ICON_SIZE = 1024
START_ICON_SIZE = 152
START_ICON_RADIUS = 34


def load_source() -> Image.Image:
    """读取原图像素；后续缩放不会重绘或重新着色。"""
    if not SOURCE.is_file():
        raise FileNotFoundError(f"缺少用户提供的图标原图: {SOURCE}")
    with Image.open(SOURCE) as image:
        if image.format != "PNG":
            raise ValueError("ico.png 必须是 PNG 文件")
        return image.convert("RGBA")


def make_background(source: Image.Image) -> Image.Image:
    """完整保留原图内容，仅将整张图等比例缩放到分层图标要求的尺寸。"""
    return source.resize((ICON_SIZE, ICON_SIZE), Image.Resampling.LANCZOS)


def make_foreground() -> Image.Image:
    """提供合法的透明前景；原图的全部视觉内容保留在背景图层。"""
    return Image.new("RGBA", (ICON_SIZE, ICON_SIZE), (0, 0, 0, 0))


def make_start_icon(source: Image.Image) -> Image.Image:
    """启动图标直接使用原图内容，仅加系统图标式的圆角透明遮罩。"""
    resized = source.resize((START_ICON_SIZE, START_ICON_SIZE), Image.Resampling.LANCZOS)
    scale = 8
    mask = Image.new("L", (START_ICON_SIZE * scale, START_ICON_SIZE * scale), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, START_ICON_SIZE * scale - 1, START_ICON_SIZE * scale - 1),
        radius=START_ICON_RADIUS * scale,
        fill=255,
    )
    mask = mask.resize((START_ICON_SIZE, START_ICON_SIZE), Image.Resampling.LANCZOS)
    resized.putalpha(mask)
    return resized


def main() -> None:
    source = load_source()
    background = make_background(source)
    foreground = make_foreground()
    start_icon = make_start_icon(source)

    for directory in ICON_DIRS:
        directory.mkdir(parents=True, exist_ok=True)
        background.save(directory / "background.png", format="PNG", optimize=True)
        foreground.save(directory / "foreground.png", format="PNG", optimize=True)
    START_ICON.parent.mkdir(parents=True, exist_ok=True)
    start_icon.save(START_ICON, format="PNG", optimize=True)
    print("已使用 ico.png 原始配色更新分层图标与启动图标。")


if __name__ == "__main__":
    main()
