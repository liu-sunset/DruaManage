"""Check core documentation links and palette values."""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class ProjectDocsTest(unittest.TestCase):
    def test_current_links(self):
        for name in ("AGENTS.md", "docs/design/ui-ux-design.md", "docs/engineering-lessons.md"):
            file = ROOT / name
            current = file.read_text(encoding="utf8")
            for link in re.findall(r"\]\(([^)]+)\)", current):
                if ":" not in link and not link.startswith("#"):
                    self.assertTrue((file.parent / link.split("#")[0]).exists(), (file, link))

    def test_documented_colors_match_both_themes(self):
        doc = (ROOT / "docs/design/ui-ux-design.md").read_text(encoding="utf8")
        rows = re.findall(r"\| (`[^|]+) \| (#[A-F0-9]{6}) \| (#[A-F0-9]{6}) \|", doc)
        self.assertTrue(rows)
        for index, mode in enumerate(["base", "dark"], 1):
            path = ROOT / "entry/src/main/resources" / mode / "element/color.json"
            palette = {x["name"]: x["value"] for x in json.loads(path.read_text())["color"]}
            for row in rows:
                for key in re.findall(r"`(\w+)`", row[0]):
                    self.assertEqual(palette[key], row[index], key)
