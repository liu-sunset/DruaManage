"""发布配置静态回归：只发布平板版本，并保留正式签名与已获批的代理提醒能力。"""

import json
import re
import subprocess
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def read_json5_object(path: Path) -> dict:
    """读取仅含注释与尾逗号的 JSON5；不依赖第三方解析库。"""
    text = path.read_text(encoding="utf-8")
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = re.sub(r"(?m)^\s*//.*$", "", text)
    text = re.sub(r",(\s*[}\]])", r"\1", text)
    return json.loads(text)
class ReleaseReadinessTest(unittest.TestCase):
    def test_only_tablet_is_declared_in_main_and_test_modules(self) -> None:
        for relative in (
            "entry/src/main/module.json5",
            "entry/src/ohosTest/module.json5",
        ):
            module = read_json5_object(ROOT / relative)["module"]
            self.assertEqual(module["deviceTypes"], ["tablet"], relative)

    def test_bundle_name_and_display_names_stay_consistent(self) -> None:
        app = read_json5_object(ROOT / "AppScope/app.json5")["app"]
        self.assertEqual(app["bundleName"], "com.example.druamanage")
        self.assertEqual(app["label"], "$string:app_name")

        app_strings = read_json5_object(
            ROOT / "AppScope/resources/base/element/string.json"
        )["string"]
        values = {item["name"]: item["value"] for item in app_strings}
        self.assertEqual(values["app_name"], "药期提醒")

        entry_strings = read_json5_object(
            ROOT / "entry/src/main/resources/base/element/string.json"
        )["string"]
        values = {item["name"]: item["value"] for item in entry_strings}
        self.assertEqual(values["EntryAbility_label"], "药期提醒")
        self.assertEqual(values["home_title"], "药期提醒")

    def test_release_keeps_only_required_agent_reminder_permission(self) -> None:
        module = read_json5_object(ROOT / "entry/src/main/module.json5")["module"]
        permissions = [item["name"] for item in module["requestPermissions"]]
        self.assertEqual(permissions, ["ohos.permission.PUBLISH_AGENT_REMINDER"])

    def test_default_product_uses_named_release_signing_config(self) -> None:
        profile = read_json5_object(ROOT / "build-profile.json5")
        configs = profile["app"]["signingConfigs"]
        self.assertCountEqual([config["name"] for config in configs], ["release", "debug"])
        config = next(item for item in configs if item["name"] == "release")
        self.assertEqual(config["type"], "HarmonyOS")
        material = config["material"]
        self.assertEqual(material["keyAlias"], "druamanageRelease")
        self.assertEqual(material["signAlg"], "SHA256withECDSA")
        self.assertTrue(material["profile"].endswith("DruaManageReleaseProfileRelease.p7b"))
        self.assertTrue(material["certpath"].endswith("DruaManageRelease.cer"))
        self.assertNotIn("__RELEASE_", json.dumps(material, ensure_ascii=False))

        products = {item["name"]: item for item in profile["app"]["products"]}
        self.assertEqual(products["default"]["signingConfig"], "release")
        self.assertEqual(products["debug"]["signingConfig"], "debug")

    def test_local_release_material_cannot_be_committed(self) -> None:
        ignored = (ROOT / ".gitignore").read_text(encoding="utf-8").splitlines()
        self.assertIn(".release-signing/", ignored)

    def test_git_ignores_generated_files_but_keeps_test_sources(self) -> None:
        ignored = [
            "entry/.test/report.xml", "entry/build/debug/output.hap",
            ".debug-signing/profile.json", "local.key", "signing.pfx",
            ".env.local", "scripts/__pycache__/check.pyc", ".venv/pyvenv.cfg",
        ]
        tracked = [
            "entry/src/test/New.test.ets", "entry/src/ohosTest/ets/test/New.test.ets",
            "oh-package-lock.json5", ".env.example", ".env.template",
        ]
        result = subprocess.run(
            ["git", "check-ignore", "--no-index", "--", *ignored, *tracked], cwd=ROOT,
            text=True, capture_output=True, check=True,
        )
        self.assertEqual(result.stdout.splitlines(), ignored)


if __name__ == "__main__":
    unittest.main(verbosity=2)
