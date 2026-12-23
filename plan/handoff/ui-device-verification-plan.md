# 后续计划：新 UI 的设备验收与打磨

- 状态：待启动（等用户确认后再执行）
- 依赖：`docs/design/ui-ux-design.md`、`entry/src/main/ets/pages/*`
- 前置事实：`devecocli build` 已成功（未签名）；`hvigorw test` 单测全绿；`devecocli check lint` 0 error（仅 1 条既有 Warning）。

## 目标与验收标准

目标：在目标设备上验证新 UI 的平板双栏 / 手机单栏、深色模式、大字体、键鼠与读屏表现，并完成签名与部署链路。

验收标准：

1. 配置 signingConfigs 后，`devecocli build` 产出已签名 HAP，`devecocli run` 可部署到平板模拟器 / MatePad 真机 / 手机。
2. 平板 ≥600vp 显示左列表右编辑双栏，手机单栏 Push；分屏 / 自由窗口 / 横竖屏切换不丢状态。
3. 深色模式、大字体下首页 / 编辑 / 设置无截断；通知未开启引导与「已购新药」路径可用。
4. 按 `docs/development-plan.md` 5.3 手测清单过一遍 FR-1/2/3/4/5/7/8/9/10，并留存截图 / 录屏。
5. 键盘焦点顺序、读屏语义、转场无 >20ms 长帧在真机核验。

## 里程碑

```text
V0 签名链路：配置 signingConfigs，构建并部署到平板模拟器
V1 设备验收：双栏 / 单栏、深色、大字体、通知路径、手测清单
V2 打磨：手机底部页签（如需）、清理 showToast/showDialog/getContext 弃用警告、600vp 断点微调
V3 交付：全量截图 / 录屏 / 性能证据归档，更新设计文档为「已确认」
```

## 风险与待确认

- 首次签名需华为账号与 AGC 应用信息（bundleName 待最终确定）。
- `NavigationMode.Auto` 的实际分栏阈值需在目标设备上核验后再固化。
- 当前顶栏「设置」入口是手机与平板统一方案；如需手机底部页签，在 V2 补做。
