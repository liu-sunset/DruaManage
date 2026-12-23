# 后续计划：统一本机 Codex CLI 版本

- 状态：待启动（等用户确认后再执行）
- 目标：让当前用户通过 `codex` 命令调用与 Codex 桌面端兼容的同一版本，避免独立 CLI 读取桌面端生成的配置时失败。
- 范围：只处理本机 Codex CLI 的安装与 PATH 优先级，不修改项目业务代码和 MCP 服务配置。

## 证据

- PATH 中的 `codex` 为 npm 全局安装的 `0.130.0`；读取当前配置时因 `models.json` 中的 `reasoning_effort = "max"` 无法解析而失败。
- 桌面端当前运行的构建带 `codex-cli 0.179.0`；使用该构建可以在不修改配置的情况下成功管理 MCP 服务。
- `harmonyos_developer_knowledge` 已通过桌面端构建的全局 MCP 配置生效，MCP 初始化握手返回 HTTP 200。

## 验收标准

1. 在新终端执行 `codex --version` 时，调用与桌面端兼容的版本。
2. `codex mcp list` 和 `codex mcp get harmonyos_developer_knowledge` 能正常解析当前用户配置，退出码为 0。
3. `codex mcp list` 中仍保留 `harmonyos_developer_knowledge`，状态为 `enabled`，URL 为 `https://connect-api.cloud.huawei.com/api/developerknowledge/mcp`。
4. 重启终端后重复上述命令，结果一致。

## 建议步骤

1. 确认桌面端构建的升级、回退与自动更新方式，以及 npm 全局命令的维护责任。
2. 选择升级 npm 全局 CLI 或调整 PATH 优先级，让 `codex` 稳定指向兼容版本。
3. 在新终端完成全部验收命令，并记录测试结果。

## 风险

- 直接修改 PATH 可能与 Codex 后续自动更新或 npm 全局升级产生冲突，实施前应选择可持续的维护方式。
