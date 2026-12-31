# 药期提醒 · 开发进度

截至 2026-12-31，配置版本 1.0.2，HarmonyOS 7（SDK 26.0.0），仅声明平板。参见 [工程入口](../AGENTS.md)、[界面交接](../plan/handoff/ui-implementation-plan.md)。

| 提交 | 已完成 | 验证范围 |
|---|---|---|
| `7dce293` | 手绘主题、完整字体、可折叠侧栏、晨昏时钟、药品包装选择 | MatePad 11.5 明暗主题、表单与空状态 |
| `63b9175` | 统一返回控件，修复药箱层级，增加转场，调整导航间距 | [真机记录](../plan/handoff/ui-device-verification-plan.md) |
| `4e0c076` | 合并今日计划、条目与打卡读取 | 本地构建、80 项 ArkTS 和 18 项 Python 测试通过。静态检查 0 错误、12 条提示 |

## 数据与提醒

- 药品及计划使用本地关系数据库。旧药品表按需补充 `package_type`，默认瓶装。隐私同意后才申请通知权限。代理提醒权益、实际送达和跳转需分开验证。
- [今日清单查询](../entry/src/main/ets/service/MedicationService.ets) 按计划时间、计划 ID、条目位置、条目 ID 排序。条目软删除条件和打卡日期条件留在 `LEFT JOIN` 内，保留空计划和未打卡条目。跳过计入已处理，空计划不算完成。
- [等价性回归](../scripts/test_daily_read.py) 使用内存 SQLite。20 个计划、600 个条目时，单次读取由 22 次查询降至 1 次。此结果仅代表查询次数，尚无真机耗时数据。

---

<details>
<summary>历史方案（仅供追溯，以下状态和验收要求已失效）</summary>

# 药品过期提醒应用（HarmonyOS 7 平板）开发文档

- 文档状态：待对齐（带「待确认」标记的为我的默认方案，需要你确认后替换）
- 日期：2026-12-22
- 目标设备：Huawei MatePad 11.5 2026（平板），同时兼容 phone
- 配套设计文档：[2026-12-22-medicine-expiry-reminder-design.md](superpowers/specs/2026-12-22-medicine-expiry-reminder-design.md)，两文档冲突时以本文档为准
- 环境事实：DevEco CLI 1.3.1-stable 已安装；平板模拟器（MatePad Pro 13）正在运行；真机尚未接入

## 0. 待对齐问题（先看这里）

以下按重要性排序，括号内是我的默认方案。你逐条回复「默认」或给出偏好即可，我据此修订本文档并进入开发。

1. 提醒节奏：默认「进入提醒期（默认提前 7 天）立即提醒一次 + 到期日当天再次提醒」，提前天数与到期日提醒时间可在设置页自定义。
2. 药品字段：名称、到期日必填；规格、数量、批号可选（默认），是否需要厂家、存放位置、备注。
3. 「已处理（已购新药）」状态：需要（默认），标记后停止后续提醒；还是直接删除记录。
4. 已过期药品在列表中的展示：保留在「已过期」分区（默认）／ 自动隐藏。
5. 数据规模：个人或家庭小药箱、几十条（默认）／ 大量药品。
6. 应用显示名：暂定「药期提醒」（默认）／ 你指定。
7. 包名 bundleName：待你提供（如 com.<你>.druamanage），签名和发布前必须确定。
8. 深色模式：支持（默认，成本低，用资源限定词目录实现）／ 只做浅色。
9. 主色调：医疗蓝绿色系（默认）／ 你指定品牌色。

## 1. UI 设计

### 1.1 信息架构

三个页面：首页（列表）、新增/编辑页、设置页。通知点击直达编辑页。不做独立详情页，编辑页即详情（轻量原则）。

### 1.2 首页

```text
┌─────────────────────────────────────────────┐
│ 药期提醒                              ＋新增  │
│ ┌─────────────────────────────────────────┐ │
│ │ ⚠ 即将过期 3 种 · 已过期 1 种   查看  │ │
│ └─────────────────────────────────────────┘ │
│ [通知未开启，点击去开启]   ← 仅权限被拒时显示  │
│ 未处理 ｜ 已处理                              │
│ ┌─────────────────────────────────────────┐ │
│ │ ⬤橙 阿莫西林胶囊  0.5g×24 片             │ │
│ │     到期 12-29 · 剩余 7 天    [已购新药]  │ │
│ ├─────────────────────────────────────────┤ │
│ │ ⬤红 布洛芬片      0.2g×30 片             │ │
│ │     到期 12-23 · 已过期 1 天    [已购新药]│ │
│ ├─────────────────────────────────────────┤ │
│ │ ⬤绿 维生素 C      100 片                 │ │
│ │     到期 2027-05-01 · 剩余 130 天         │ │
│ └─────────────────────────────────────────┘ │
│ ⚪ 底栏：首页 · 设置                           │
└─────────────────────────────────────────────┘
```

规则：列表按「即将过期 → 已过期 → 正常」分区排序，同区按到期日升序；行内徽标颜色表示状态；点行进编辑页；「已购新药」按钮直接标记已处理；长按弹菜单（编辑 / 删除）。

### 1.3 新增 / 编辑页

```text
┌─────────────────────────────────────────────┐
│ ‹ 返回         新增药品                保存  │
│ 名称 *      [_________________________]     │
│ 规格        [_________________________]     │
│ 数量        [____]      批号 [________]     │
│ 到期日 *    [ 2026-12-29              ▾ ]   │
│ 说明：选择到期日后将自动创建提醒              │
│ ─────────────────────────────────────────── │
│ 删除该药品              ← 仅编辑态，二次确认  │
└─────────────────────────────────────────────┘
```

规则：名称与到期日必填，保存前校验；到期日用系统 DatePicker，可录入过去日期（立即标为已过期且不建提醒）；保存后返回首页并滚动定位到该药。

### 1.4 设置页

```text
┌─────────────────────────────────────────────┐
│ 设置                                        │
│ 通知        已开启 / 未开启        [去开启]  │
│ 提醒方案    进入提醒期 7 天 / 到期日 09:00   │
│ 数据        保存在本机，请保持系统备份开启    │
│ 关于        药期提醒 v1.0.0                  │
└─────────────────────────────────────────────┘
```

通知未开启时点击「去开启」调 `openNotificationSettingsWithResult`，窗口关闭后刷新状态。

### 1.5 通知样式

- 进入提醒期通知：已进入提醒期时立即发送，标题「药品即将过期」，内容「{名称} 还有 {N} 天到期，请及时购买新药」。
- 到期日通知：标题「药品今天到期」，内容「{名称} 今天到期，请检查是否已购新药」。
- 点击通知打开对应药品编辑页；每条通知 `notificationId` 唯一，互不覆盖。

### 1.6 视觉与适配

- 颜色用语义化资源分层：在 `resources/base/element/color.json` 与 `resources/dark/element/color.json` 定义同名 token（`status_danger`、`status_warning`、`status_success`、`bg_page`、`text_primary` 等），状态色为红/橙/绿，具体色值实现时对照[系统色彩规范](https://developer.huawei.com/consumer/cn/doc/doccenter-ux-design/color-0000001776857164)。
- 平板用 [GridRow/GridCol](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-references/ts-container-gridrow) 断点做自适应：列表内容区在宽屏上限 840vp 居中，表单上限 560vp，间距用 vp 相对单位。
- 深色模式跟随系统，全部颜色、图标走资源引用，不用硬编码色值。
- 字体用系统默认字体体系，不做自定义字体；数字日期用等宽展示避免跳动。

## 2. 技术栈

| 层 | 选型 | 说明 |
|---|---|---|
| 系统与 SDK | HarmonyOS 7（API 26.0.0） | 与工程 `build-profile.json5` 一致，MatePad 11.5 2026 支持 |
| 语言 / UI | ArkTS + ArkUI 声明式（Stage 模型） | 单 `entry` 模块，`deviceTypes` 补 `tablet` |
| 页面路由 | Navigation + NavPathStack | 系统推荐，通知点击用 wantAgent 携带药品 id 直达编辑页 |
| 数据存储 | `@ohos.data.relationalStore` | 单表 `medicine`，日期存「自 1970-01-01 的天数」整数 |
| 提醒 | `@ohos.reminderAgentManager`（日历提醒） | 应用被杀、设备重启后仍由系统代管触发 |
| 通知 | `@kit.NotificationKit`（notificationManager） | 授权、渠道、点击 wantAgent |
| 权限 | `ohos.permission.PUBLISH_AGENT_REMINDER`（normal/system_grant） | module.json5 声明；通知授权运行时请求 |
| 测试 | hypium 1.0.25 + hamock 1.0.0 | 已在 `oh-package.json5` devDependencies，无新增第三方依赖 |
| 工具链 | DevEco Studio 26.0.0、DevEco CLI 1.3.1-stable、hdc | 构建、lint、签名、部署、日志、UI 检查 |
| 网络 | 不接入 | 离线单机，不申请联网权限 |

目录结构（`entry/src/main/ets/`）：

```text
pages/          Index.ets（首页）、EditMedicine.ets、Settings.ets
model/          Medicine.ets（数据类与状态枚举）
db/             DbHelper.ets（建表、迁移）
service/        MedicineService.ets（CRUD）、ReminderService.ets（发布/取消/对账）
common/         DateUtils.ets（天数差）、StatusUtils.ets（状态与颜色映射）
entryability/   EntryAbility.ets（启动、权限引导、wantAgent 路由）
```

## 3. 开发流程（交给 AI agents 开发）

### 3.1 事实源与上下文

每个开发 agent 动手前必须读完本文件与配套设计文档，以两份文档为唯一事实源；遇到文档未覆盖且影响结果的决策，停下来向用户对齐，不得自作主张改需求。

### 3.2 变更纪律（来自仓库 AGENTS.md）

每次改动完成即创建对应 git commit；每次改动同步编写或更新测试，并在交付前保证构建、lint、单测、手测全部通过。签名材料、`.env` 等已被 `.gitignore` 排除，永不提交。

### 3.3 任务划分与并行

按里程碑串行推进（M0 → M4），一个里程碑一个负责 agent，避免多人同时改同一模块；互不重叠的独立任务才允许并行，由根 agent 汇总并解决冲突。

### 3.4 迭代循环（每个任务）

读文档 → 实现 → 自测（lint、单测、构建）→ 手测清单核对 → commit → 更新文档/进度 → 交付报告（含 commit hash、测试结果、遗留风险）。

### 3.5 命令与权限边界

- 只读与检查可自主执行：`devecocli docs`、`device list`、`log`、`ui screenshot`、`ui layout`、`check lint`。
- 构建、部署、签名属沙箱外操作（`build`、`run`、`signature generate`、`auth login`），必须经用户确认后执行，或把命令交给用户在终端运行。
- 首次签名链路：`devecocli auth login` → AGC 建应用确定包名 → `devecocli signature generate --product default` → `devecocli build` → `devecocli run --device <serial>`。
- 快速迭代：小改动用 `devecocli run --apply <file>` 增量部署；UI 微调可用 `--hotreload` 会话，用完必须停止后台进程。

### 3.6 交付门禁（缺一不可）

`devecocli check lint` 0 error；hypium 单测全绿；对应里程碑手测清单全过；工作区除预期外无未提交改动。

### 3.7 常见故障速查

代理提醒报 1700001（通知未授权）、1700002（30 条配额满，先对账清理再按优先级降级）、签名不一致（`run --uninstall` 或重新生成签名）、真机连不上（开发者模式 + USB 调试 + hdc 授权）、模拟器镜像卡住（不自动重试，转人工处理）。详见配套设计文档第 10 节。

## 4. 实现功能

### 4.1 功能清单（对应设计文档 FR-1 至 FR-10）

1. 新增药品：名称、到期日必填；规格、数量、批号可选；保存即建提醒。
2. 编辑药品：改到期日先取消旧提醒再重建；其他字段改动不重建。
3. 删除药品：二次确认，同步取消全部提醒。
4. 状态计算：剩余天数 = 到期日 − 今天（按本地日期）；<0 已过期、0–7 即将过期、>7 正常。
5. 列表：即将过期置顶，其后已过期，最后正常；分区徽标颜色。
6. 提醒：默认进入提醒期（提前 7 天）立即提醒一次，到期日当天按设置时间（默认 09:00）再次提醒；提前天数 1–30 天与提醒时间可在设置页修改。
7. 通知点击：wantAgent 带药品 id 打开编辑页；记录已删则回首页并提示。
8. 已处理状态：标记后取消剩余提醒，移入「已处理」标签页，可恢复。
9. 权限引导：首次请求通知授权；被拒后应用内常驻引导 + 半模态设置页。
10. 应用内兜底：首页汇总卡显示即将过期/已过期数量，不依赖通知权限。

### 4.2 数据表

```sql
CREATE TABLE IF NOT EXISTS medicine (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  spec TEXT,
  quantity INTEGER,
  batch_no TEXT,
  expiry_day INTEGER NOT NULL,
  handled INTEGER NOT NULL DEFAULT 0,
  reminder_t7 INTEGER,
  reminder_t0 INTEGER,
  first_reminded INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_medicine_expiry ON medicine(expiry_day);
CREATE INDEX IF NOT EXISTS idx_medicine_handled ON medicine(handled);
```

### 4.3 提醒服务要点

- 保存/改期：`publishReminder(ReminderRequestCalendar)` 得到 reminderId 后写回数据库；改期先 `cancelReminder` 旧 ID（忽略 1700003）。
- 提醒方案：`advanceDays` 1–30（默认 7）、`hour/minute`（默认 09:00）持久化到 preferences；保存后重建全部提醒。
- 立即提醒：保存药品或对账时已在提醒期内，使用 `notificationManager.publish` 立即通知一次并记录 `first_reminded`；到期日当天仍按设置时间提醒。
- 30 条配额：只约束系统代理提醒，按目标时间排序（同日到期日提醒优先）；放不下的药品在首页标「未建提醒」，对账时空出配额自动补建。
- 对账：启动与回前台时 `getValidReminders()` 与库内 ID 比对，补建缺失、取消孤儿。
- 删除/已处理：取消对应提醒并把 ID 置空。

### 4.4 日期纯函数约定

`DateUtils.diffDays(todayEpochDay, expiryEpochDay)` 返回整数天数差；禁止手写闰年/跨年逻辑，统一走系统 Date 换算；6、7、8 天是测试钉死的边界。

## 5. 功能测试

### 5.1 单元测试（hypium，`entry/src/test`）

| 用例 | 输入 | 期望 |
|---|---|---|
| 天数差-当天 | 到期日=今天 | 0，状态为即将过期 |
| 天数差-临界 | 6 / 7 / 8 天 | 分别为 6 / 7 / 8，7 天属即将过期，8 天属正常 |
| 天数差-闰年 | 到期日 2 月 29 日（闰年/非闰年各一） | 换算正确，无解析异常 |
| 天数差-跨年 | 12-31 → 1-1 | 1 天 |
| 状态映射 | -1 / 0 / 7 / 8 天 | 已过期 / 即将过期 / 即将过期 / 正常 |
| 提醒计划 | 剩余 10 天、7 天、3 天、当天、已过期 | 计划提前提醒+到期日 / 立即+到期日 / 立即+到期日 / 立即+当天按时间 / 不建 |
| 配额策略 | 16 种药 × 2 条 | 30 条配额内按到期日优先分配，第 16 种标注未建提醒 |

### 5.2 服务层测试（hamock mock reminderAgentManager）

改期先取消旧 ID 再发布；删除/已处理取消全部提醒；对账补建与清理孤儿；1700002 触发配额降级；通知未授权时不重复弹框。

### 5.3 手测清单（按 FR 对号）

| 步骤 | 期望 | 覆盖 |
|---|---|---|
| 新增并保存药品 | 列表正确分区，徽标颜色正确 | FR-1/4/5 |
| 编辑到期日 | 旧提醒消失，新提醒按新日期触发 | FR-2 |
| 删除药品 | 二次确认后记录与提醒一并消失 | FR-3 |
| 新增剩余 7 天药品，设置提前 7 天、09:00 | 保存后立即收到一次通知，到期日 09:00 再收到一次，点击进入编辑页 | FR-6/7 |
| 到期日当天 08:57 新增药品 | 立即提醒一次，不重复发送 09:00 到期日通知 | FR-6 |
| 划掉应用、重启设备后等待到点 | 提醒仍触发 | FR-6 |
| 标记已购新药 | 后续不再提醒，记录移入已处理，可恢复 | FR-8 |
| 拒绝通知授权后再打开 | 常驻引导显示，点「去开启」跳系统设置，授权后消失 | FR-9 |
| 关闭通知权限 | 首页汇总卡仍正确显示数量 | FR-10 |

### 5.4 异常路径与设备矩阵

- 异常：录入过去日期（标记已过期不提醒）、通知点击时记录已删（回首页提示）、1700001/1700002 错误路径、系统时间被回拨后的对账重建。
- 设备矩阵：平板模拟器（当前运行中）覆盖日常开发；交付前必须在 Huawei MatePad 11.5 2026 真机过一遍手测清单（USB 连接 + hdc 授权）。
- 门槛：`devecocli check lint` 0 error，全部单测绿，5.3 清单全过。

## 6. 里程碑与验收

- M0 工程就绪：`deviceTypes` 加 `tablet`、声明权限、签名配置打通、空壳应用在模拟器跑通。验收：模拟器启动成功。
- M1 数据层：建表、DAO、日期与状态纯函数。验收：5.1 单测全绿。
- M2 录入与列表：三个页面、分区徽标、已处理状态。验收：5.3 中 FR-1/2/3/4/5/8 全过。
- M3 提醒：发布/取消/对账、配额策略、通知跳转、权限引导。验收：5.3 中 FR-6/7/9/10 全过，含重启验证。
- M4 交付：lint 清零、全量测试、真机验收、本文档与设计文档改为「已确认」。验收：交付门禁全过。

## 7. 参考来源

- 设计文档：docs/superpowers/specs/2026-12-22-medicine-expiry-reminder-design.md
- 后台代理提醒 API：https://developer.huawei.com/consumer/cn/doc/harmonyOS-references/js-apis-reminderagentmanager
- 通知授权与设置页：https://developer.huawei.com/consumer/cn/doc/HarmonyOS-references/js-apis-notificationmanager
- 栅格布局 GridRow：https://developer.huawei.com/consumer/cn/doc/HarmonyOS-references/ts-container-gridrow
- 系统色彩规范：https://developer.huawei.com/consumer/cn/doc/doccenter-ux-design/color-0000001776857164
- HarmonyOS 7（API 26.0.0）升级适配：https://developer.huawei.com/consumer/cn/doc/doccenter-release-notes/upgrade-adaptation

</details>
