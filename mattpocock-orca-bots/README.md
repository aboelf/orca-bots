# `mattpocock/skills` → Orca 1+4 研发 Bot 编队（无绑定 / 不含 Shipper）

本目录将 [`mattpocock/skills`](https://github.com/mattpocock/skills)（已内置于仓库 [`../vendor/mattpocock-skills/skills/`](../vendor/mattpocock-skills/skills/)）内化为一套 **1 个主控 Bot（`matt`）+ 4 个职责分离专家 Bot（`mp-planner`、`mp-builder`、`mp-reviewer`、`mp-retro`）** 的 Orca 配置包。

与现有 [`pstack-orca-bots`](../pstack-orca-bots/README.md)（`triage` / `builder` / `reviewer` / `coach`）**完全独立共存**，不绑定特定仓库，且**不含自动合并/发布（Shipper）**。

## 目录结构

```text
mattpocock-orca-bots/
├── adapters/
│   └── orca-mattpocock-adapter.md  # 共享契约：技能按需加载、1+4 通信、模型表、Tracker 与交付包
├── bots/
│   ├── matt/SOUL.md                # 主控与 ask-matt 路由器（不改代码，不做二传手采访）
│   ├── mp-planner/SOUL.md          # HITL 对齐、领域建模、Spec/Tickets、Triage、Wayfinder
│   ├── mp-builder/SOUL.md          # TDD 实现、implement-spec 任务图编排、Bug 诊断
│   ├── mp-reviewer/SOUL.md         # 零写权限双轴审查（Standards + Spec）与可选 PR 草稿
│   └── mp-retro/SOUL.md            # 环境复盘与代码架构深化体检（HTML 报告）
├── scripts/
│   └── configure-orca-bots.sh      # 复制自包含副本（--copy-bundles）或软链 + orca bot set
└── README.md
```

## 1+4 架构与 HITL / AFK 分流机制

```text
                          [用户需求 / 任意 Orca 仓库]
                                      │
                                      ▼
                     matt (claude-sonnet-5-5, medium, self)
                        ask-matt 路由 + AFK 流水线编排
        ┌─────────────────────────────┼─────────────────────────────┐
        │ HITL（直接对话，不传话）      │ AFK（question/reply 唤醒）   │ AFK / 体检
        │ --type handoff --chat new   │ --type question --chat new  │ --type question
        ▼                             ▼                             ▼
  mp-planner                    mp-builder                    mp-retro
  (gemini-4-neon, high, self)   (claude-opus-5-5, high)       (claude-sonnet-5-5)
  grill-with-docs → to-spec     workers 隔离 worktree         retro（7 类复盘）
  → to-tickets / wayfinder /    implement / implement-spec /  improve-codebase-
  triage / prototype / research tdd / diagnosing-bugs         architecture /
        │                             │ reply                       software-factory
        │ 审批通过，交回稀疏指针         ▼
        └──► handoff 回 matt     mp-reviewer (gemini-4-neon, high, 异构零写)
                                 并行 Standards + Spec 双轴 + 确定性门禁
                                      │ reply
                          ┌───────────┴───────────┐
                          │ BLOCK (≤2 轮重试)      │ PASS / PASS+NOTES
                          └──► 退回 mp-builder     ▼
                           >2 轮进 Needs you   Verified Deliverable Packet
                                               （可选 pr 草稿 / 接入自定义 shipper）
```

**核心设计原则：**
- **AFK 阶段由 `matt` 串联闭环**：`matt` 用 `--type question --chat new` 派单，专家 Bot 完成后用 `orca orchestration reply --id <msg_id>` 自动唤醒 `matt`，无需轮询。
- **HITL 阶段绝不做传话筒**：`grill-with-docs`、`wayfinder`、交互式 `triage` 等需要与人多轮对齐的任务，`matt` 用 `--type handoff --chat new` 把人直接切到 `mp-planner` 新对话，保住 Matt 强调的 unbroken Smart Zone；审批后再把稀疏指针交回 `matt`。
- **所有专家 Bot 均可单独直连使用**。

## 技能 → Bot 完整映射表（28 项）

| 技能 | 归属 Bot | 备注 |
| --- | --- | --- |
| `ask-matt` | `matt` | 入口路由与 `PHASE-BOUNDARIES.md` 边界判断 |
| `grill-me`（无仓库）, `wait-what`, `to-questionnaire`, `teach` | `matt`（直接处理） | 轻量独立生产力技能（`mp-planner` 也可调用 `wait-what`/`to-questionnaire`） |
| `setup-matt-pocock-skills` | `mp-planner` | 首次按仓库配置 tracker / triage labels / domain layout |
| `grill-with-docs`, `grilling`, `domain-modeling` | `mp-planner` | 同窗维护 `GLOSSARY.md` 与稀疏 ADR |
| `to-spec`, `to-tickets` | `mp-planner` | 确认最高测试 seam；tracer-bullet 切片与阻塞边 |
| `triage` (+ `AGENT-BRIEF.md`, `OUT-OF-SCOPE.md`) | `mp-planner` | 含 AI 免责声明、查重与 `.out-of-scope/` 核查 |
| `wayfinder` | `mp-planner` | 每次会话最多解 1 张决策票（并发 `research` 除外） |
| `prototype`, `research` | `mp-planner` | 隔离 worker 跑 `prototype/<name>` / `research/<name>` |
| `handoff` | `mp-planner` / `mp-builder` | 跨 harness / 目录 / 分叉任务时写便携交接文档 |
| `implement`, `implement-spec`, `tdd` | `mp-builder` | 隔离 worktree、红绿竖切、DAG frontier 并发与 merger |
| `diagnosing-bugs` | `mp-builder` | 6 阶段严格门禁：先造红灯闭环，再提假设 |
| `wizard` | `mp-builder` | 遇到必须人工完成的凭证/控制台步骤时生成交互脚本 |
| `codebase-design` | `mp-builder` / `mp-reviewer` / `mp-retro` | 共享深模块词汇表（`module`/`interface`/`depth`/`seam` 等） |
| `code-review` | `mp-reviewer` | 并行 **Standards**（含 Fowler 12 味）+ **Spec** 双轴审查 |
| `pr` | `mp-reviewer` | 按需草拟 PR 描述（可视化 Summary + Evidence + 门禁风险） |
| `retro` | `mp-retro` | 读取 `writing-for-agents`，7 维度环境复盘，优先确定性检查 |
| `improve-codebase-architecture` | `mp-retro` | YAGNI 热点扫描 + deletion test + `$TMPDIR` HTML 报告 |
| `writing-for-agents` | `mp-retro` | Steering 文件与 Skill 写作规范 |
| `software-factory` | `mp-retro` | 工厂设计词汇与三道刹车（检查/自动审查/人工审查） |

> 注：Matt 的 user-invoked 技能（`disable-model-invocation: true`）不会自动出现在技能列表中，因此脚本从 `vendor/mattpocock-skills/skills/` 同步副本后，各 Bot 在执行前直接读取自身目录 `./skills/<skill>/SKILL.md`（无全局回退路径）。

## 快速启用步骤

### 1. 在 Orca UI 创建 5 个 Bot
（Orca 要求由你在界面确认创建，CLI 不能静默创建。）

| Bot 名称 | 一句话 Purpose（可直填） | 对应 `SOUL.md` |
| --- | --- | --- |
| `matt` | `Commander and ask-matt workflow router for the mattpocock Orca bot fleet; routes HITL alignment directly to mp-planner and orchestrates the AFK mp-builder -> mp-reviewer -> optional mp-retro pipeline without editing code or shipping.` | [`bots/matt/SOUL.md`](bots/matt/SOUL.md) |
| `mp-planner` | `HITL alignment, domain modeling, spec/ticket slicing, wayfinder mapping, and issue triage bot; keeps the Smart Zone unbroken and hands sparse, agent-ready pointers back to matt without editing production code.` | [`bots/mp-planner/SOUL.md`](bots/mp-planner/SOUL.md) |
| `mp-builder` | `TDD implementer, implement-spec task-graph orchestrator, and disciplined bug diagnostician; executes in isolated Orca worker worktrees and hands ready branches to mp-reviewer without merging to main or shipping.` | [`bots/mp-builder/SOUL.md`](bots/mp-builder/SOUL.md) |
| `mp-reviewer` | `Zero-edit independent reviewer that runs parallel Standards and Spec review axes plus deterministic checks and emits a Verified Deliverable Packet (and optional pr draft) without merging or shipping.` | [`bots/mp-reviewer/SOUL.md`](bots/mp-reviewer/SOUL.md) |
| `mp-retro` | `Environment retrospective and codebase architecture deepening bot; analyzes primary session logs, surveys hot spots for shallow modules, and proposes durable improvements without silently rewriting code or steering files.` | [`bots/mp-retro/SOUL.md`](bots/mp-retro/SOUL.md) |

### 2. 复制自包含副本到各 Bot 目录（推荐，便于同步给团队）

每个 `~/.orca/bots/<name>/` 会获得独立的文件副本（无软链、无个人用户名硬编码路径）：`SOUL.md`、`orca-mattpocock-adapter.md` 和该 Bot 对应的 `skills/` 子集：

```bash
./scripts/configure-orca-bots.sh --copy-bundles
```

> 若仅在本机高频迭代 `SOUL.md`，也可改用 `--link-souls` 建立软链（同步给团队前再跑一次 `--copy-bundles`）。

如需同时开启每周复盘（周五 18:30）或架构体检（周日 10:00）定时任务：

```bash
./scripts/configure-orca-bots.sh --copy-bundles --with-retro-cron --with-arch-cron
```

## 使用示例（任意未来仓库）

- **统一入口（推荐）**：直接找 `matt`：
  - *模糊需求*：「仓库 `/path/to/repo`，我想加 `<功能>`，帮我走 mattpocock 流程。」→ `matt` 转交 `mp-planner` 新对话，你直接完成 `grill-with-docs` → `to-spec` → `to-tickets` 后自动交回 `matt` 开发与双轴审查。
  - *已有 spec/ticket*：「仓库 `<name>`，基于 `main` 按 `.scratch/<slug>/` 跑 `implement-spec`。」→ `matt` 自动驱动 `mp-builder` → `mp-reviewer`（`BLOCK` 最多自动修 2 轮）。
  - *查难 bug*：「仓库 `<name>`，诊断 `<现象>`。」→ `mp-builder` 先建红灯复现闭环。
  - *单独双轴审查*：「仓库 `<name>`，review since `main`。」→ `mp-reviewer` 输出分离的 `## Standards`、`## Spec` 和交付包。
- **未来接入自定义 Shipper**：所有流程均停在 [`adapters/orca-mattpocock-adapter.md`](adapters/orca-mattpocock-adapter.md) 定义的 YAML **Verified Deliverable Packet**（包含 `standards_axis`、`spec_axis`、`fixed_point`、`head_sha`、`patch_id`、`checks_evidence`、`verdict` 与可选 `pr_draft_path`），随时可接到你的自定义发布流程。
