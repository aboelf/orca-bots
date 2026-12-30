# Orca Bots

无绑定、不含自动发布（Shipper）的两套 Orca 多 Bot 研发编队配置包，彼此独立共存。

## 包含内容

- [`mattpocock-orca-bots/`](mattpocock-orca-bots/README.md)：基于 `mattpocock/skills` 的 **1+4 Bot 编队**（`matt`、`mp-planner`、`mp-builder`、`mp-reviewer`、`mp-retro`）
- [`pstack-orca-bots/`](pstack-orca-bots/README.md)：基于 `backnotprop/pstack` 的 **4 Bot 编队**（`triage`、`builder`、`reviewer`、`coach`）

## 快速开始

在 Orca UI 中创建对应 Bot 后，执行脚本同步自包含配置副本（`SOUL.md`、适配契约与映射 skills）：

```bash
# 同步 mattpocock 1+4 编队
cd mattpocock-orca-bots && ./scripts/configure-orca-bots.sh --copy-bundles

# 同步 pstack 4-bot 编队
cd pstack-orca-bots && ./scripts/configure-orca-bots.sh --copy-bundles
```

详细分工、模型预设、技能映射与可选定时任务见各自子目录的 README。
