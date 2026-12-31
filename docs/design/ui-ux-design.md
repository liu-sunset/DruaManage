# 药期提醒 · 平板 UI/UX 设计规范

面向 HarmonyOS 7 平板。[浏览器原型](../ui-preview/index.html) 使用模拟数据，原生导航、持久化和系统提醒以 [Index.ets](../../entry/src/main/ets/pages/Index.ets) 及对应服务为准。

## 字体与线条

- 应用文字统一使用 Ma Shan Zheng，包含时钟数字、标题、按钮、表单值、占位文字、选择器三种状态、提示和确认操作。系统权限窗口与系统栏由鸿蒙绘制。
- 在 `Index.aboutToAppear` 注册 [完整字体](../../entry/src/main/resources/rawfile/MaShanZheng.ttf)。引用 `theme/Ink.ets` 的 `INK`，随包保留 [OFL 许可](../../entry/src/main/resources/rawfile/OFL.txt)。新文案检查缺字，图标用图形资源。
- 双铃闹钟、药瓶和导航图标使用 `resources/{base,dark}/media/ink_*`。返回箭头使用 `ink_back.svg`，随 `brand_ink` 着色。

## 浅色与深色

| 用途 | 资源名 | 浅色 | 深色 |
|---|---|---|---|
| 画布 | `canvas` | #FCF8F1 | #26211E |
| 手账与药品插画底 | `brand_subtle` | #E8D9C8 | #40352E |
| 主按钮与强调文字 | `brand`、`brand_ink` | #70584B | #E8D9C8 |
| 主按钮文字 | `on_brand` | #FCF8F1 | #33271F |
| 正文 | `text_primary` | #402F26 | #FFF3E4 |
| 控件边框 | `control_border` | #877563 | #B9A38D |
| 分隔线 | `divider` | #C9C6C1 | #65574F |

颜色来自 [浅色资源](../../entry/src/main/resources/base/element/color.json) 和 [深色资源](../../entry/src/main/resources/dark/element/color.json)。修改时同步 `ThemePalette.test.ets` 的对比度断言和浏览器预览。背景延伸至系统栏，交互区域保留安全区。

## 今日与侧栏

- 宽度达到 720 vp 时可展开手账，宽度取视口的 40%，最多 540 vp。日期、待办、插图和导航共用背景。四个入口等宽居中，每列 52–84 vp，底部内边距 14 vp。
- 收起或进入其他页面后保留 68 vp 竖栏，四个入口上下居中。侧栏宽度过渡 260 ms。切换主题不改变布局。
- 空计划展示当前时间和「制定计划」。有计划时展示所选计划的时间，默认优先未完成计划。按时间切换日出、太阳和月牙。支持逐项打卡、更多操作中跳过、撤销。

## 页面与返回

| 入口 | 行为 |
|---|---|
| 今日 | 清空子页面，回到首页 |
| 计划 | 查看每日计划、打卡、进入新增或编辑。每行一种药，支持预览 |
| 药箱 | 筛选到期状态，查看详情，标记已购新药或恢复。新增和编辑可选瓶装、滴剂、软管 |
| 设置 | 查看通知状态、调整提前天数与到期日提醒时间 |

顶级切换替换旧分支。计划、药箱和设置使用淡入淡出，详情和编辑页从右侧滑入。各页共用 `InkHeader` 的 48 vp 手绘返回按钮，隐藏系统默认按钮。药品详情返回药箱，药箱返回今日。编辑页返回实际来源页。
