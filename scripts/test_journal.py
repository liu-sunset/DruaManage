"""Guard the shared typeface, component styling and tablet artwork."""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MAIN = ROOT / "entry/src/main"


class JournalTest(unittest.TestCase):
    def test_font_and_license(self):
        raw = MAIN / "resources/rawfile"
        self.assertEqual((raw / "MaShanZheng.ttf").read_bytes()[:4], b"\0\1\0\0")
        self.assertIn("SIL Open Font License", (raw / "OFL.txt").read_text(encoding="utf8"))
        home = (MAIN / "ets/pages/Index.ets").read_text(encoding="utf8")
        self.assertIn("familySrc: $rawfile('MaShanZheng.ttf')", home)
        self.assertIn("MaShanZheng.ttf", (ROOT / "docs/ui-preview/style.css").read_text(encoding="utf8"))

    def test_ink_on_all_text_controls(self):
        for file in (MAIN / "ets/pages").glob("*.ets"):
            source = file.read_text(encoding="utf8")
            controls = re.findall(r"^ +(?:Text|Button|TextInput|TextArea)\(", source, re.M)
            self.assertEqual(len(controls), source.count(".fontFamily(INK)"), file.name)
            self.assertEqual(len(re.findall(r"^ +(?:TextInput|TextArea)\(", source, re.M)),
                             source.count(".placeholderFont({ family: INK })"), file.name)
            self.assertEqual(len(re.findall(r"^ +(?:DatePicker|TimePicker)\(", source, re.M)) * 3,
                             source.count("font: { family: INK }"), file.name)

    def test_hand_drawn_back_and_animated_routes(self):
        pages = MAIN / "ets/pages"
        header = (MAIN / "ets/components/InkHeader.ets").read_text(encoding="utf8")
        self.assertIn("app.media.ink_back", header)
        self.assertIn("this.pathStack.pop(true)", header)
        for page in pages.glob("*.ets"):
            code = page.read_text(encoding="utf8")
            count = code.count("NavDestination()")
            self.assertGreater(count, 0, page.name)
            for token in ("InkHeader({", ".hideBackButton(true)", ".systemTransition("):
                self.assertEqual(count, code.count(token), page.name)
        home = (pages / "Index.ets").read_text(encoding="utf8")
        self.assertIn("this.openRoot('Cabinet'", home)
        self.assertIn("this.pathStack.setPathStack([new NavPathInfo(name, param)], true)", home)
        self.assertIn("this.pathStack.clear(true)", home)

    def test_clock_and_loading_states_are_reactive(self):
        source = (MAIN / "ets/pages/Index.ets").read_text(encoding="utf8")
        self.assertIn("Text(formatMedicationTime(this.displayedMinutes()))", source)
        self.assertIn("this.action('制定计划'", source)
        self.assertNotIn("this.action(this.summaryActionLabel()", source)

    def test_resources_match_native_palette_tests(self):
        source = (MAIN.parent / "test/ThemePalette.test.ets").read_text(encoding="utf8")
        for mode, group in [("base", "LIGHT"), ("dark", "DARK_WALNUT")]:
            folder = MAIN / "resources" / mode
            data = json.loads((folder / "element/color.json").read_text(encoding="utf8"))
            expected = source.split("const " + group + ": Palette = {")[1].split("};")[0]
            self.assertEqual({x["name"]: x["value"] for x in data["color"]},
                             dict(re.findall(r"'(\w+)': '(#\w+)'", expected)))
            for key in ["scene", "08", "12", "20", "drop", "jar", "tube", "theme", "fold"]:
                self.assertTrue((folder / "media" / f"ink_{key}.png").is_file())
