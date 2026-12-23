# 药期提醒 UI/UX 设计方案（简约大气 · 鸿蒙）

- 文档状态：已对齐、待评审落地
- 日期：2026-12-23
- 目标设备：Huawei MatePad 11.5 2026（平板，优先）＋ 手机（兼容）
- 系统与工具：HarmonyOS 7（API 26.0.0）、ArkTS + ArkUI 声明式（Stage 模型）
- 对齐结论（2026-12-23）：视觉气质＝克制蓝 + 大留白；信息架构＝平板双栏 / 手机单栏；交付范围＝设计规范 + ArkUI 落点
- 配套文档：`docs/development-plan.md`、`docs/superpowers/specs/2026-12-22-medicine-expiry-reminder-design.md`；本方案只覆盖 UI/UX 与 ArkUI 映射，不改变产品功能决策
- 来源等级：H1 华为官方文档、H2 OpenHarmony 官方文档、H3 官方样例观察、H4 项目建议 / House Style。未标注来源的数值均为 House Style，需真机核验

## 1. Product Context Card

```yaml
目标设备: Huawei MatePad 11.5 2026（平板，优先）；手机兼容
窗口形态: 全屏为主；平板可进入分屏 / 自由窗口
主要输入: 触摸（主）；平板键盘盖、鼠标 / 触控板（次）
API_Level: 26.0.0（HarmonyOS 7）
主题与字号: 浅色 / 深色；默认字号与放大字号
语言方向: 简体中文为主，预留文本折行
无障碍状态: 读屏可用、颜色不作唯一状态信号、动效有低运动替代
任务入口: 首页（药品列表）为唯一常驻入口；通知点击直达编辑
任务模式: 设计模式（新设计基线 + 可执行 ArkUI 落点）
平台版本档案: HarmonyOS 7 / API 26，系统组件优先
项目人格: 简约大气、克制可靠、医疗专业但不冰冷
可用证据: 两份现有文档；Index.ets / EditMedicine.ets / Settings.ets / 颜色资源
假设: 提醒节奏沿用「T-7 + 到期日各一次」；保留「已处理」；数据量几十条；折叠屏不在 V1 范围
```

## 2. Evergreen Principle Baseline

本方案不变的底层原则：

1. 任务清晰优先：用户打开应用后 3 秒内能回答「哪些药要处理、怎么处理」。
2. 系统能力优先：能用系统组件默认行为就不自定义，自定义必须证明必要。
3. 反馈即时但状态真实：按下即反馈；保存 / 删除的成功播报只在数据库与提醒服务真实确认后发生。
4. 连续而不阻塞：转场可打断，快速连续点击不锁输入；离手动效从当前显示状态继续。
5. 层级与可读性：用留白、字号、字重和语义色建立层级，不靠大面积装饰。
6. 无障碍默认开启：语义、焦点、对比度、动态字体从一开始就纳入，不事后补。

## 3. Platform Version Profile

目标平台表现（Versioned Platform Layer，核验日期 2026-12-23）：

- 系统组件默认行为优先：`Button`、`TextInput`、`DatePicker`、`List`、`Navigation`、`Tabs` 的默认按压、焦点、选中与动效尽量保留。
- 导航：目标架构使用 `Navigation` + `NavPathStack`，宽屏用分栏模式、窄屏用堆栈模式。现有代码使用 `@ohos.router`，迁移是实施项而非本方案要复刻的现状。
- 布局：`vp` 管布局、`fp` 管字体；8vp 基础网格；宽屏用 `GridRow/GridCol` 或 `Navigation` 分栏，不做「手机页面等比放大」。
- 视觉：以系统蓝为主色，语义色红 / 橙 / 绿只做状态点级；深浅色全部走资源 Token，页面不散落裸色值。
- 字体：系统默认 HarmonyOS Sans 体系，不引入第三方字体。

## 4. Project Personality Overlay

应保留的产品特征：

- 克制的医疗工具感：干净、可信、低干扰，不追求「热闹」。
- 状态即重点：红 = 已过期、橙 = 即将过期、绿 = 正常，色彩只用于表达任务状态。
- 留白即层级：白卡片 + 浅灰页面底，用间距和字重分层，不用重阴影和玻璃拟态。

不应套用的通用风格：大面积玻璃模糊、大圆角堆叠、错峰瀑布入场、发光拖尾。

允许的 House Style：状态色轻底胶囊徽标、卡片圆角 16vp、首屏列表最多 5 项轻微错峰入场（低运动下关闭）。

## 5. 任务、信息架构与导航

### 5.1 信息架构

```text
药期提醒
├── 首页（药品列表，常驻入口）
│   ├── 待处理汇总卡
│   ├── 未处理 / 已处理 页签
│   └── 状态分区列表（即将过期 → 已过期 → 正常）
├── 新增 / 编辑药品（首页的子层，平板右栏 / 手机 Push）
└── 设置（平级低频入口，手机底部页签 / 平板工具栏图标）
```

层级控制在三层以内：首页 → 编辑；通知点击经 wantAgent 直达编辑页。

### 5.2 导航形态转换

| 层级 | 窄窗口（手机） | 宽窗口（平板） |
| --- | --- | --- |
| 平级入口 首页 / 设置 | 底部页签 | 设置收敛为顶栏图标，列表常驻左栏 |
| 父子 列表 → 编辑 | Push 独立页 | 左栏列表 + 右栏编辑，同屏呈现 |
| 通知直达 | Push 编辑页 | 右栏定位到对应药品并选中 |

同一套数据与状态在两种形态间保持一致，只改变布局与导航表现（H2 导航转换原则）。

### 5.3 首页结构

手机（单栏，自上而下）：

1. 顶栏：标题「药期提醒」＋ 右侧「设置」图标、「新增」主按钮。
2. 待处理汇总卡：大数字展示「即将过期 N」「已过期 M」，一眼看清待办。
3. 通知未开启引导条（仅被拒时出现）：文案 + 「去开启」动作。
4. 「未处理 / 已处理」分段页签。
5. 状态分区列表：未处理内按「即将过期 / 已过期 / 正常」分节，行内徽标颜色与汇总卡同语义；已处理按到期日倒序。

平板（双栏）：左栏承载上述列表；右栏承载编辑表单或空态。

### 5.4 编辑页结构

字段顺序固定为「名称（必填）→ 规格 → 数量 → 批号 → 到期日（必填）」，说明文案放在到期日旁。主操作「保存」常驻右下（或顶栏右侧），编辑态才显示「删除该药品」危险操作，删除前二次确认。

## 6. 设备、窗口、输入与适配策略

### 6.1 断点与布局策略

- 阈值建议：容器可用宽度 ≥ 600vp 进入双栏，< 600vp 回退单栏（H4，真机核验后微调）。
- 左栏宽度：320–420vp，默认约 360vp，窄于阈值时退化为全屏列表。
- 单栏表单限宽：≤ 560vp 居中，避免长表单拉伸到难以阅读的宽度。
- 策略组合：双栏（列表 + 编辑）、延伸（列表行在宽屏可展示更多字段）、缩进（设置页内容限宽）、折行（多操作按钮在窄屏换行）。

### 6.2 输入归一

- 触摸：主路径可单手完成；点击目标不小于 48vp（H4，待真机核验）；长按不承载唯一核心功能。
- 鼠标 / 触控板：列表行与操作按钮有悬停态，右键或长按弹「编辑 / 删除」菜单作为补充。
- 键盘：焦点顺序从左栏到右栏；Enter 保存、Esc 返回 / 取消；保存键不抢输入框焦点。
- 窗口变化（分屏 / 自由窗口 / 横竖屏）：以宽度断点重排，不丢失已选中的药品与未提交表单。

### 6.3 适配评审表

| 项目 | 证据要求 |
| --- | --- |
| 最小 / 最大窗口 | 截图 + 运行 |
| 横竖屏 | 截图 + 运行 |
| 分屏 / 自由窗口 | 运行 |
| 大字体 | 截图 |
| 浅色 / 深色 | 截图 |
| 触摸 / 鼠标 / 键盘 | 真机 |
| 焦点顺序 | 录屏 |
| 状态保留 | 运行 |

## 7. 控件状态、视觉 Token 与 Motion Token

### 7.1 色彩 Token（浅色 / 深色）

已存在值沿用仓库现状，新增值标 `*`。全部为 House Style，对比度在验收阶段用工具核验。

| Token | 语义 | 浅色 | 深色 |
| --- | --- | --- | --- |
| bg_page | 页面底 | #F1F3F5 | #121212 |
| bg_card | 卡片 / 输入底 | #FFFFFF | #1E1E1E |
| bg_card_pressed * | 卡片按下 | #F2F4F7 | #242424 |
| text_primary | 主文本 | #182431 | #E6E6E6 |
| text_secondary | 次文本 | #99182431 | #99FFFFFF |
| text_tertiary * | 弱文本 / 占位 | #66182431 | #66FFFFFF |
| divider | 分隔线 | #0D182431 | #1AFFFFFF |
| primary | 主色 / 链接 | #0A59F7 | #3D7FFF |
| primary_pressed * | 主色按下 | #0A4FD9 | #2E6BEF |
| primary_subtle * | 主色轻底 | #1A0A59F7 | #1A3D7FFF |
| status_danger | 已过期 | #E84026 | #FF6B62 |
| status_danger_bg * | 已过期轻底 | #1AE84026 | #1AFF6B62 |
| status_warning | 即将过期 | #FF8A00 | #FFB03A |
| status_warning_bg * | 即将过期轻底 | #1AFF8A00 | #1AFFB03A |
| status_success | 正常 | #00A868 | #3DD68C |
| status_success_bg * | 正常轻底 | #1A00A868 | #1A3DD68C |

规则：状态色只出现在状态徽标、汇总数字与错误提示；主色只承担「可点击 / 当前选中 / 链接」语义，不与状态色混用。

### 7.2 字体与数字

系统默认字体，`fp` 单位，支撑动态字号。

| 层级 | 字号 / 字重 | 用途 |
| --- | --- | --- |
| display | 28fp / Bold | 汇总大数字 |
| title | 24fp / Bold | 页面标题 |
| headline | 18fp / Medium | 分节标题 |
| body | 16fp / Regular | 主文本、输入 |
| subhead | 14fp / Regular | 次文本、日期 |
| caption | 12fp / Regular | 徽标、弱提示 |
| button | 15fp / Medium | 按钮 |

日期与剩余天数用固定宽度区域承载，避免数字跳动破坏对齐；若目标 SDK 支持等宽数字特性则优先使用。

### 7.3 间距、圆角与控件

- 基础网格 8vp，细节 4vp；页面左右边距手机 16vp、平板 24vp。
- 卡片内边距 16vp，列表项间距 8vp，分组间距 24vp。
- 圆角：卡片 16vp、输入 12vp、胶囊按钮 / 页签 18vp（H4）。
- 控件高度：输入 48vp、主按钮 48vp、行内次按钮 32vp。
- 阴影：默认不叠重阴影，靠 `bg_card` 与 `bg_page` 对比和 `divider` 分层。

### 7.4 控件状态覆盖

每个可交互元素在适用输入下覆盖：正常、禁用、按下、焦点、激活、悬停、加载、成功 / 失败。列表行补「选中」态：平板右栏打开时，左栏对应行用 `primary_subtle` 轻底 + 左侧主色条标识当前项（`accessibilitySelected` 同步）。

### 7.5 Motion Token

语义层 Token，不在页面散落裸时长：

```text
MotionTokens
├── duration: instant 100 / short 150 / local 200 / full 300 (ms)
├── curve: standard / decelerate / accelerate / follow / settle
├── distance / scale / stagger
└── policy: 低运动替代、高频路径禁用装饰动效
```

| Token | 值 / 语义 | 场景 | 来源 |
| --- | --- | --- | --- |
| duration.instant | 100ms | 颜色 / 状态色切换 | H2 公开参考 |
| duration.short | 150ms | 小元素淡入淡出 | H2 公开参考 |
| duration.local | 200ms | 局部列表变化 | H2 公开参考 |
| duration.full | 300ms | 右栏内容切换 / 长距离移动 | H2 公开参考 |
| curve.standard | Curve.FastOutSlowIn | 视线内状态变化 | H2 语义 |
| curve.decelerate | Curve.LinearOutSlowIn | 元素进入视线 | H2 语义 |
| curve.accelerate | Curve.FastOutLinearIn | 元素退出视线 | H2 语义 |
| curve.follow | curves.responsiveSpringMotion() | 手势跟手 | H2 API 默认 |
| curve.settle | curves.springMotion() | 离手回稳 | H2 API 默认 |

行为封装建议：`PressFeedback`（系统默认为主，需补强时只做局部缩放 / 透明度）、`RowFeedback`（悬停 + 选中）、`StaggeredEntrance`（仅首次，每项 20ms，最多 5 项）、`StateMorph`（状态色 100ms 交叉淡化）、`MotionPolicy`（低运动统一开关）。

## 8. 异步状态与动效

本应用是本地单机应用，异步点集中在保存、删除、对账与权限检查。统一状态模型：

```ts
enum SubmissionState { Idle, Pending, Confirmed, Failed }
```

规则：

- 按下只表示「系统已收到输入」，不等同于成功。
- 保存 / 删除在 Pending 期禁用主按钮并显示进度；Confirmed 才播报成功 Toast 并返回 / 移除行。
- Failed 显示原因并提供重试；对账在后台静默进行，不打断用户。
- 不把动画时长当作业务完成时钟；快速连续点击不产生排队动画，以最新一次有效操作为准。
- 通知权限状态是真实读取结果：未授权才显示常驻引导，授权后立即消失。

动效只承担「反馈输入、解释层级、维持连续性」，去掉不影响理解的一律不保留。

## 9. 无障碍与性能预算

无障碍：

- 图标按钮（设置、返回、新增）提供 `accessibilityText`；状态徽标同时有文本语义，颜色不是唯一信号。
- 列表行、页签、表单分组提供准确的 `accessibilityGroup` / `accessibilitySelected` / 角色语义。
- 大字体（fp）下表单不截断，右栏在窄窗退化时关键操作仍可达。
- 低运动：位移改透明度、去掉过界与弹跳，成功 / 失败语义不依赖运动。

性能预算：

- 列表几十条量级可用 `ForEach`，但目标实现预留 `LazyForEach` 数据源，便于数据量上升。
- 出现 / 消失优先 `transition`；连续位置 / 缩放用图形变换，不在手势帧里改 `width/height`。
- 同一参数的状态变化合并进一个 `animateTo`；不在 `onChange` 高频回调里做重活。
- 目标：交互与转场期间无 >20ms 长帧（H4，真机 SmartPerf / 长帧分析核验）。

## 10. First Interactive Prototype Plan

```text
P0 Token 落地：颜色 / 字体 / 间距 / 圆角 / MotionToken 写入资源与常量
P1 双栏壳：Navigation + 左栏列表 + 右栏空态；手机单栏；断点切换
P2 页面与状态：首页分区列表、编辑表单、设置页、通知引导、空态 / 错误态
P3 动效与适配：按下 / 选中 / 状态色过渡、深色模式、大字体、低运动替代
P4 验证：模拟器 + MatePad 真机 + 手机，触摸 / 键鼠 / 读屏 / 性能
```

每个 Prototype 阶段完成后构建并跑对应验收项，不把全部页面一次重写。

## 11. Acceptance Matrix

| 验收项 | 标准 | 证据 |
| --- | --- | --- |
| 任务清晰 | 打开首页 3 秒内识别待处理数量与最紧急药品 | 真机手测 |
| 导航可解释 | 手机 Push / 平板右栏，返回与选中关系一致 | 录屏 |
| 双栏适配 | ≥600vp 分栏、<600vp 单栏，切换不丢状态 | 截图 + 运行 |
| 状态反馈 | 保存 / 删除按下即反馈，成功播报真实 | 真机手测 |
| 控件状态 | 正常 / 禁用 / 按下 / 焦点 / 悬停 / 选中完整 | 真机 + 键盘 |
| 深色模式 | 全部 Token 可读，状态色语义一致 | 截图 |
| 大字体 | 表单与列表不截断、不溢出 | 截图 |
| 无障碍 | 读屏语义正确，颜色非唯一信号 | 读屏录屏 |
| 性能 | 转场无 >20ms 长帧，快速连续操作不卡 | SmartPerf |

结论阈值：任一关键路径方向 / 返回关系错误、主要交互无即时反馈、重要功能不可被辅助工具理解、目标设备严重截断或不可操作，均判「不通过」；存在未关闭 Major 判「有条件通过」。

## 12. ArkUI 落点映射

| 设计需求 | 优先 ArkUI 落点 | 备注 |
| --- | --- | --- |
| 双栏 / 单栏自适应 | `Navigation` + `NavPathStack` + `NavigationMode.Auto` | 宽屏分栏、窄屏堆栈；现有 `@ohos.router` 需迁移 |
| 左栏宽度约束 | `navBarWidthRange` / `navBarWidth` | 与 600vp 断点配合（H4） |
| 非导航断点补充 | `GridRow` / `GridCol`（`breakpoints`） | 表单限宽、卡片栅格 |
| 分区列表 | `List` + `ListItemGroup` + `ListItem` | 数据量预留 `LazyForEach` |
| 页签 | `Tabs`（`BarMode.Fixed`）或自定义分段控件 | 选中态与焦点态分开 |
| 汇总卡 | `Row` / `Column` + 语义色 Token | 数字用 display 字号 |
| 表单 | `TextInput`、`DatePicker`、`Button` | 校验用内联错误文本 |
| 出现 / 消失 | `transition(TransitionEffect.OPACITY...)` | id 稳定，快速切换可打断 |
| 状态过渡 | 单个 `animateTo` 合并同参属性 | 不用多个相同参数动画 |
| 跟手 / 回稳 | `curves.responsiveSpringMotion()` / `curves.springMotion()` | 本应用无拖拽主路径，默认不启用 |
| 共享关系 | `geometryTransition()`（可选） | 仅列表行标题 → 编辑标题，验证叠加后启用 |
| 无障碍 | `accessibilityText` / `accessibilityDescription` / `accessibilityGroup` / `accessibilitySelected` | 自绘语义用虚拟无障碍节点 |
| 性能 | `.translate()` / `.scale()` 优先于改 `width/height` | 持续动画避免重新布局 |

API 与默认行为以目标 SDK（API 26）文档和本地编译为准。

## 13. 系统默认 vs 自定义边界

| 层 | 内容 |
| --- | --- |
| 系统默认 | Button / TextInput / DatePicker / List / Tabs / Navigation 的按压、焦点、选中、默认转场 |
| 项目语义封装 | `PressFeedback`、`RowFeedback`、`StaggeredEntrance`、`StateMorph`、`MotionPolicy` |
| 业务自定义 | 状态徽标、分区逻辑、汇总卡、双栏选中态 |
| 自绘 | V1 不引入自绘组件；确需时补无障碍虚拟节点 |

自定义只覆盖系统能力不能满足任务的部分，且必须通过无障碍与性能检查。

## 14. 假设与待验证项

- 600vp 分栏阈值、左栏 320–420vp、触摸目标 48vp、圆角与间距均为 House Style，需真机核验。
- `NavigationMode.Auto` 在 API 26 的分栏阈值与行为以官方文档和编译结果为准。
- 现有三页使用 `@ohos.router`，落地时迁移到 `Navigation + NavPathStack`；通知直达编辑的 wantAgent 参数透传需回归。
- 提醒节奏、字段集合、已处理状态、深色模式沿用现有产品默认，不在本方案内重新决策。
- 折叠屏不在 V1 范围；若后续支持，再补铰链遮挡与展开态策略。
