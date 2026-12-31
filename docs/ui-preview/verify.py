"""Run with Python, Playwright and Microsoft Edge installed."""
from pathlib import Path
from playwright.sync_api import sync_playwright

with sync_playwright() as pw:
    browser = pw.chromium.launch(channel="msedge")
    page = browser.new_page()
    errors = []
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.set_default_timeout(3000)
    page.goto(Path(__file__).with_name("index.html").resolve().as_uri())
    assert page.evaluate("async()=> (await document.fonts.load('32px Ink','今日用药')).length")

    def click(label):
        page.get_by_role("button", name=label, exact=True).first.click()

    def check_nav(expanded):
        nav = page.locator(".rail nav button")
        assert nav.count() == 4
        first, last = nav.first.bounding_box(), nav.last.bounding_box()
        if expanded:
            art = page.locator("#journal .art").bounding_box()
            assert first["y"] == last["y"] >= art["y"] + art["height"]
        else:
            assert first["x"] == last["x"] and first["y"] < last["y"]

    page.evaluate("Promise.all(document.getAnimations().map(a=>a.finished))")
    check_nav(True)
    for slot in ["08:00 / 已处理", "20:00", "12:30"]:
        click(slot)
        assert page.get_by_role("img", name=slot[:5]).is_visible()
        assert page.locator(".face time").inner_text() == slot[:5]
    assert page.evaluate("""() => ['04:59','06:37','12:18','23:46'].every(t=>{
        const box=document.createElement('div')
        box.innerHTML=dial(t)
        return !box.innerHTML.includes('undefined') &&
          [...box.querySelectorAll('path')].every(p=>p.getTotalLength()>0)
    })""")
    click("收起今日用药")
    page.wait_for_function("document.querySelector('#journal').offsetWidth===0")
    page.evaluate("Promise.all(document.getAnimations().map(a=>a.finished))")
    check_nav(False)
    click("计划")
    click("今日")
    assert page.locator("#fold").get_attribute("aria-expanded") == "false"
    click("展开今日用药")
    page.wait_for_function("document.querySelector('#journal').offsetWidth>300")
    for w, h in [(1280, 800), (800, 1280), (390, 844)]:
        page.set_viewport_size(dict(width=w, height=h))
        for mode in range(2):
            for title in ["今日", "计划", "药箱", "设置"]:
                click(title)
                assert page.evaluate("document.documentElement.scrollWidth<=innerWidth")
                assert page.evaluate("""[...document.querySelectorAll('button,input,label,textarea,time,span,h1,h2,p')]
                  .every(node => getComputedStyle(node).fontFamily === 'Ink')""")
            page.locator("#theme").click()

    click("今日")
    click("收起今日用药")
    face = page.locator(".dial").bounding_box()
    assert face["x"] >= 0 and face["x"] + face["width"] <= 390
    click("完成打卡")
    click("展开今日用药")
    click("收起今日用药")
    click("撤销")
    click("更多操作")
    click("今日跳过")
    assert "今日已跳过" in page.locator(".clock").inner_text()
    click("撤销")
    click("20:00")
    assert page.locator(".doses section").count() == 2
    click("计划")
    click("＋ 新建计划")
    page.fill("textarea", "甲\n乙")
    page.fill("dialog input[type=time]", "22:00")
    click("保存")
    assert page.locator("article").count() == 4
    page.locator("article").last.locator(".link").click()
    assert page.input_value("textarea") == "甲\n乙"
    click("删除")
    click("确认删除")
    click("药箱")
    click("＋ 新增药品")
    page.fill("[name=name]", "测试")
    page.fill("[name=date]", "2026-10-01")
    click("保存")
    click("已过期")
    page.locator(".item").click()
    click("标记已购新药")
    click("已处理")
    page.locator(".item").click()
    click("编辑药品")
    click("删除")
    click("确认删除")
    assert page.locator(".item").count() == 0
    click("设置")
    page.fill("[name=days]", "2")
    page.uncheck("[name=notify]")
    click("保存设置")
    click("今日")
    click("展开今日用药")
    click("通知未开启 / 去设置")
    assert not page.is_checked("[name=notify]")
    click("药箱")
    click("即将过期")
    assert page.locator(".item").count() == 0
    click("设置")
    click("重置演示")
    click("收起今日用药")
    click("计划")
    for _ in range(3):
        click("编辑计划")
        click("删除")
        click("确认删除")
    click("今日")
    click("制定计划")
    page.fill("textarea", "\n".join(["药品" * 50] * 30))
    click("保存")
    assert page.locator(".doses section").count() == 30
    assert not errors, errors
    browser.close()
