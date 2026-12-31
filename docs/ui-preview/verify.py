from pathlib import Path
from playwright.sync_api import sync_playwright

with sync_playwright() as pw:
    browser = pw.chromium.launch(channel="msedge")
    page = browser.new_page()
    errors = []
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.goto(Path(__file__).with_name("index.html").resolve().as_uri())
    page.set_default_timeout(3000)
    assert page.evaluate("async()=> (await document.fonts.load('32px Ink','今日用药')).length")
    for w,h in [(1280,800),(800,1280),(390,844)]:
        page.set_viewport_size(dict(width=w,height=h))
        for mode in range(2):
            for i in range(3):
                page.locator("#ideas button").nth(i).click()
                assert page.evaluate("document.documentElement.scrollWidth<=innerWidth")
                if i == 0:
                    row = page.locator(".row").nth(1)
                    row.click()
                    assert row.get_attribute("aria-pressed") == "true"
                    row.click()
                elif i == 1:
                    page.locator("main .primary").click()
                    assert page.locator("main .primary").inner_text() == "撤销打卡"
                    page.locator("main .primary").click()
                else:
                    page.locator(".item").first.click()
                    assert "2027.01.05" in page.locator("dialog").inner_text()
                    page.keyboard.press("Escape")
            page.locator("#theme").click()
    assert not errors, errors
    browser.close()
