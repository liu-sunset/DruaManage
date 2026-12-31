# 药期提醒（DruaManage）

HarmonyOS 平板应用，ArkTS + ArkUI，单模块 `entry`。当前配置版本 1.0.2，仅声明 `tablet`。开发进度见 [开发记录](docs/development-plan.md)，界面改动先看 [设计规范](docs/design-language.md) 和 [页面交互](docs/design/ui-ux-design.md)。

## 开发进度与代码入口

源码位于 `entry/src/main/ets/`，从 `entryability/EntryAbility.ets` 启动，首页为 `pages/Index.ets`。

- **药品管理**已支持药品增删改、到期状态和过期提醒。看 `EditMedicine`、`MedicineService`、`ReminderService`，提醒参数在 `Settings` 配置。
- **用药计划**已支持每日重复提醒、今日打卡和撤销。看 `EditMedication`、`TodayMedication`、`MedicationService`、`MedicationReminderService`。两条业务线共用 `db/DbHelper.ets` 管理本地关系数据库。
- **手绘界面**采用可折叠手账侧栏、晨昏闹钟和药箱。原生与 [浏览器预览](docs/ui-preview/index.html) 共用 `rawfile/MaShanZheng.ttf`（OFL），所有应用文字使用 `theme/Ink.ets` 的 `INK`，勿漏按钮、占位符和选择器。
- **导航与性能**：手绘返回统一用 `components/InkHeader.ets`。`MedicationService.getToday` 一次查询读取当天清单，保留空计划、未打卡条目及排序。
- **验证边界**：MatePad 11.5 已验证手绘界面和导航（`63b9175`）。后续查询优化（`4e0c076`）仅完成本地验证。[真机记录](plan/handoff/ui-device-verification-plan.md) 列出未覆盖项。

## 开发与验证

- 新会话先看 `git status --short` 和 `git log -5 --oneline`，核对本摘要之后的变更。功能或验收状态变化时同步更新本页。
- ArkTS 单测在 `entry/src/test/`，运行 `hvigorw test`。调试构建用 `devecocli build --product debug`，静态检查用 `devecocli check lint`。
- `default` 产品使用 release 签名，`debug` 产品使用 debug 签名。本地回归用 `python -B -m unittest discover -s scripts`。

## 注意事项

1. 每次改动完成之后，都必须创建对应的git commit，以便后续跟踪和回滚。
2. 每次改动后，都必须编写或更新相关测试，并在交付给用户前，确保所有测试和验证全部通过。
3. 修改代码之前,先阅读[工程经验](docs/engineering-lessons.md)；发现新的通用问题时应沉淀到该文档。
