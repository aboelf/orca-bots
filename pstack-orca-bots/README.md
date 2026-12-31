# pstack → Orca 无绑定研发 Bot 编队（不含 Shipper）

本目录将仓库内置的 [`backnotprop/pstack`](https://github.com/backnotprop/pstack)（[`../vendor/pstack/`](../vendor/pstack/)）内化为一套**不绑定任何特定仓库、暂不含 `shipper`** 的 4 个常驻 Orca Bot 配置包。

## 目录结构

```text
pstack-orca-bots/
├── adapters/
│   └── orca-harness-adapter.md     # 共享适配层：模型表、验证面映射、唤醒规则、Deliverable Packet 契约
├── bots/
│   ├── triage/SOUL.md              # 需求分诊 & 架构侦察（只读）
│   ├── builder/SOUL.md             # 研发编排 & 实现主控（poteto-mode）
│   ├── reviewer/SOUL.md            # 独立对抗审查 & 实机验收（零写权限）
│   └── coach/SOUL.md               # 复盘反思 & 结构固化
├── scripts/
│   └── configure-orca-bots.sh      # 批量应用 orca bot set（可选 --with-coach-cron）
└── README.md
```

## 4 个 Bot 分工与解耦边界

```text
[任意项目需求 / 本地目录 / 工作区]
        │
        ▼
  triage   (gemini-4-neon, high, self)     ── 只读调研、reframe、architect、arena → Task Brief
        │  handoff
        ▼
  builder  (claude-opus-5-5, high, workers) ── 隔离 worktree 写代码、复现/TDD、自洁 → Ready Branch
        │  handoff
        ▼
  reviewer (gemini-4-neon, high, workers)   ── 零写权限：门禁 + 实机面 + 异构审查
        │
        ├── BLOCK ──────────────► 退回 builder（附可复现证据）
        └── PASS / PASS+NOTES ──► 输出标准 Verified Deliverable Packet
                                       │
                                       ▼
                        [未来接入你自定义的 shipper / 发布流程]

  coach (claude-sonnet-5-5, medium, workers) ── 定期检索 orca search，沉淀硬规则/验证 Skill
```

## 快速启用步骤

### 1. 在 Orca UI 创建 4 个 Bot
Orca 要求由你在界面确认创建 Bot（CLI 不能静默创建）。在 Orca 中依次创建：

| Bot 名称 | 一句话用途（可直填） | 对应 `SOUL.md` |
| --- | --- | --- |
| `triage` | Read-only intake, problem-reframing, codebase investigation, and architecture scoping bot. | [`bots/triage/SOUL.md`](bots/triage/SOUL.md) |
| `builder` | Implementation lead and poteto-mode orchestrator that delegates edits to isolated workers. | [`bots/builder/SOUL.md`](bots/builder/SOUL.md) |
| `reviewer` | Independent verification and adversarial review bot with zero business-code edit authority. | [`bots/reviewer/SOUL.md`](bots/reviewer/SOUL.md) |
| `coach` | Meta-improvement bot that turns recurring friction into durable skills, checks, or minimal SOUL diffs. | [`bots/coach/SOUL.md`](bots/coach/SOUL.md) |

### 2. 复制自包含副本到各 Bot 目录并应用配置（推荐，便于同步给团队）

使用 `--copy-bundles` 将 `SOUL.md`（普通文件，无软链）、`orca-harness-adapter.md`、`docs/harness/antigravity.md` 和该 Bot 对应的 `skills/` 副本直接复制到 `~/.orca/bots/<name>/`（零个人路径硬编码），同时应用默认 Agent / 模型 / 协作模式（不会创建 `shipper`，也不会绑定任何仓库或 GitHub/Slack 触发器）：

```bash
chmod +x ./scripts/configure-orca-bots.sh
./scripts/configure-orca-bots.sh --copy-bundles
```

> 若仅在本机高频迭代 `SOUL.md`，也可改用 `--link-souls` 建立 `SOUL.md` 软链（同时仍会同步 `orca-harness-adapter.md`、`docs/harness/antigravity.md` 与映射的 `skills/`；同步给团队前再跑一次 `--copy-bundles`）。

若想同时给 `coach` 加上每周五 18:00 的跨项目复盘定时任务（不绑定仓库）：

```bash
./scripts/configure-orca-bots.sh --copy-bundles --with-coach-cron
```

## 如何在任意未来项目上使用（无需预先绑定仓库）

项目准备好后，直接给对应 Bot 发消息并带上目标路径或 Orca 仓库名即可：

- **需求模糊 / 先做调研与架构**：对 `triage` 说：
  > 目标仓库 `/path/to/repo`（或 `orca repo list` 中的名称）。帮我分析 `<需求/问题>`，产出 Task Brief 并 handoff 给 `builder`。
- **目标明确 / 直接开发或修 Bug**：对 `builder` 说：
  > 目标仓库 `<name-or-path>`，base 分支 `main`。需求：`<目标>`。完成判定：`<可校验条件>`。做完 handoff 给 `reviewer`。
- **单独做独立验收**：对 `reviewer` 说：
  > 验收工作区 `<worktree-selector>`，对比 `<base_ref>...<head_sha>`，输出 Verified Deliverable Packet。

## 后续如何接入你的自定义 `shipper`

当前流程停在 `reviewer` 输出的标准化 **Verified Deliverable Packet**（见 [`adapters/orca-harness-adapter.md`](adapters/orca-harness-adapter.md#L76-L92)）：
- 包含 `repo`、`worktree`、`branch`、`base_ref`、`head_sha`、`patch_id`、`verdict`（`PASS` / `PASS+NOTES` / `BLOCK`）、`evidence`、`blocking_issues`、`non_blocking_followups`。
- 以后你定好自定义 `shipper` 的发布方式后，只需让 `reviewer` 在 `PASS` / `PASS+NOTES` 时将该 YAML 数据包 `handoff` 给你的 `shipper`（或触发你的自定义脚本/工作流）即可，无需改动 `triage`、`builder`、`reviewer` 内部流程。
