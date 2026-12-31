"""Check current documentation separately from folded historical notes."""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class ProjectDocsTest(unittest.TestCase):
    def test_current_links(self):
        for file in [ROOT / "AGENTS.md", *ROOT.glob("docs/**/*.md"), *ROOT.glob("plan/handoff/ui-*.md")]:
            current = file.read_text(encoding="utf8").split("<details>")[0]
            if "superpowers" in file.parts:
                current = current.splitlines()[0]
            for link in re.findall(r"\]\(([^)]+)\)", current):
                if ":" not in link and not link.startswith("#"):
                    self.assertTrue((file.parent / link.split("#")[0]).exists(), (file, link))

    def test_documented_colors_match_both_themes(self):
        doc = (ROOT / "docs/design/ui-ux-design.md").read_text(encoding="utf8").split("<details>")[0]
        rows = re.findall(r"\| (`[^|]+) \| (#[A-F0-9]{6}) \| (#[A-F0-9]{6}) \|", doc)
        self.assertTrue(rows)
        for index, mode in enumerate(["base", "dark"], 1):
            path = ROOT / "entry/src/main/resources" / mode / "element/color.json"
            palette = {x["name"]: x["value"] for x in json.loads(path.read_text())["color"]}
            for row in rows:
                for key in re.findall(r"`(\w+)`", row[0]):
                    self.assertEqual(palette[key], row[index], key)
