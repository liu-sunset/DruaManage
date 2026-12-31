# 药期提醒（DruaManage）

HarmonyOS 平板应用，ArkTS + ArkUI，单模块 `entry`。当前配置版本 1.0.2，仅声明 `tablet`。早期 [开发计划](docs/development-plan.md) 中的手机兼容等设想不代表当前实现。

## 开发进度与代码入口

源码位于 `entry/src/main/ets/`，从 `entryability/EntryAbility.ets` 启动，首页为 `pages/Index.ets`。

- **药品管理**已支持药品增删改、到期状态和过期提醒。看 `EditMedicine`、`MedicineService`、`ReminderService`，提醒参数在 `Settings` 配置。
- **用药计划**已支持每日重复提醒、今日打卡和撤销。看 `EditMedication`、`TodayMedication`、`MedicationService`、`MedicationReminderService`。两条业务线共用 `db/DbHelper.ets` 管理本地关系数据库。
- **手绘界面**采用可折叠手账侧栏、晨昏闹钟和药箱。原生与 [浏览器预览](docs/ui-preview/index.html) 共用 `rawfile/MaShanZheng.ttf`（OFL），所有应用文字使用 `theme/Ink.ets` 的 `INK`，勿漏按钮、占位符和选择器。
- **近期修复**包括首次到期提醒交由系统后台触发、通知显示药名、同意隐私说明后才申请通知权限。提醒送达和点击跳转需真机验证。[界面设备验收计划](plan/handoff/ui-device-verification-plan.md) 仍标记待启动。

## 开发与验证

- 新会话先看 `git status --short` 和 `git log -5 --oneline`，核对本摘要之后的变更。功能或验收状态变化时同步更新本页。
- ArkTS 单测在 `entry/src/test/`，运行 `hvigorw test`。构建用 `devecocli build`，静态检查用 `devecocli check lint`。
- `default` 产品使用 release 签名，`debug` 产品使用 debug 签名。图标和发布配置检查用 `python -B -m unittest discover -s scripts`。

## 注意事项

1. 每次改动完成之后，都必须创建对应的git commit，以便后续跟踪和回滚。
2. 每次改动后，都必须编写或更新相关测试，并在交付给用户前，确保所有测试和验证全部通过。
3. 修改代码之前,先阅读[工程经验](docs/engineering-lessons.md)；发现新的通用问题时应沉淀到该文档。
