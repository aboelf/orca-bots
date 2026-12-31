# Orca Bots

无绑定、不含自动发布（Shipper）的两套 Orca 多 Bot 研发编队配置包，彼此独立共存。

## 包含内容

- [`mattpocock-orca-bots/`](mattpocock-orca-bots/README.md)：基于 `mattpocock/skills` 的 **1+4 Bot 编队**（`matt`、`mp-planner`、`mp-builder`、`mp-reviewer`、`mp-retro`）
- [`pstack-orca-bots/`](pstack-orca-bots/README.md)：基于 `backnotprop/pstack` 的 **4 Bot 编队**（`triage`、`builder`、`reviewer`、`coach`）

## 上游依赖（已随仓库提交至 `vendor/`）

本仓库已直接内置以下上游仓库副本（移除嵌套 `.git`，克隆即用，详见 [`vendor/SOURCES.md`](vendor/SOURCES.md)）：

- `vendor/mattpocock-skills` ← `https://github.com/mattpocock/skills`
- `vendor/pstack` ← `https://github.com/backnotprop/pstack`

## 快速开始

在 Orca UI 中创建对应 Bot 后，执行脚本同步自包含配置副本（`SOUL.md`、适配契约与映射 skills）：

```bash
# 同步 mattpocock 1+4 编队（可先加 --dry-run 预检）
cd mattpocock-orca-bots && ./scripts/configure-orca-bots.sh --copy-bundles

# 同步 pstack 4-bot 编队（可先加 --dry-run 预检）
cd pstack-orca-bots && ./scripts/configure-orca-bots.sh --copy-bundles
```

详细分工、模型预设、技能映射与可选定时任务见各自子目录的 README。
