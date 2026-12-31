# Orca Harness Adapter for `pstack`

> Shared runtime contract for all `pstack`-based Orca bots (`triage`, `builder`, `reviewer`, `coach`).  
> Primary `pstack` paths: `./skills/` and `./docs/harness/antigravity.md` inside each bot home folder (synced from `<repo>/vendor/pstack/`).
> Each bot folder bundles its own copy of `./orca-harness-adapter.md`, `./docs/harness/antigravity.md`, and its mapped `./skills/<skill>/` directories so folders can be synced directly to teammates without symlinks or user-specific paths.

Before invoking any `pstack` skill that references Cursor tools or models, read `./docs/harness/antigravity.md` for base Antigravity mappings, then apply the **Orca overrides** below.

---

## 1. Delegation & Cross-Vendor Model Table

Choose the delegation path by scope and isolation:

| Work type | Tool / Command | Why |
| --- | --- | --- |
| Read-only in-workspace exploration | Native `invoke_subagent` (`TypeName: "research"` or `"self"`) | Fast, low overhead, stays in current workspace |
| Code-writing, isolated worktrees, live verification, cross-vendor panels (`arena` / `interrogate` / `swarm`) | `orca orchestration worker-start --environment local --worktree new-child --repo <selector> [--base-branch <ref>]` (or `--worktree <selector>` without `--repo` for read-only verification on an existing branch/worktree) | Bot home folders (`~/.orca/bots/<name>`) are plain folders, not Git repos, so new worktrees require `--repo <selector>` (from `orca repo list`) and `--base-branch <ref>` whenever targeting a non-default base branch or stacking on existing commits |

Verified model presets on this host (checked via `orca agent models`):

| Role | CLI flags |
| --- | --- |
| Primary frontier code / architecture / orchestrator | `--agent antigravity --model claude-opus-5-5 --effort high` |
| Independent cross-vendor verifier / panel seat 2 | `--agent antigravity --model gemini-4-neon --effort high` |
| Optional 3rd vendor panel seat | `--agent opencode2 --model magpie/minimax-cn/MiniMax-M4` |
| Lightweight sweep / meta-coaching | `--agent antigravity --model claude-sonnet-5-5 --effort medium` |

> Note: `opencode` requires an existing `--worktree <selector>` when `--model` is specified; use `opencode2` (Chat mode) when starting workers on new worktrees (`--worktree new-child`).

Worker kickoff rule: every `worker-start --spec` for a `pstack` implementation task MUST start with these exact lines (resolving `<bot-home>` to the calling bot's own folder, e.g. `~/.orca/bots/builder`):

```text
Read <bot-home>/skills/poteto-mode/worker.md before anything else.
Override worker.md PR/shipping rules: do NOT open a PR, push to protected branches, merge, or deploy unless explicitly instructed in this brief.
```

---

## 2. Live Verification Surface Mapping

Replace Cursor's `control-ui` and `control-cli` with the matching Orca surface:

| Target surface | Orca tool |
| --- | --- |
| Web / Electron UI | `orca browser` |
| Native macOS GUI | `orca computer` |
| iOS Simulator / Android Emulator | `orca emulator` |
| CLI / TUI / interactive shell | `orca terminal` |

`"Inconclusive"` or checking the wrong surface is never a pass.

---

## 3. Orca Communication & Wake Rules

- **No polling.** Never use `pstack`'s `watch-pr` polling scripts or `/loop` mailbox polling. Orca wakes bots and coordinators automatically when messages arrive.
- **Bot-to-bot wake.** To hand work to another bot or ask it a question, always include the required `--subject` (and use `--body-file <path>` for multi-line YAML/Markdown payloads to avoid shell quoting issues):
  - `orca orchestration send --to bot:<name> --type handoff --subject '<topic>' --body-file <path>`
  - `orca orchestration send --to bot:<name> --type question --subject '<topic>' --body-file <path>`
  - Never rely on `--type status` to wake another bot.
- **Human escalation & irreversible gates.** `orca bot item add` only accepts `--status planned|in-progress` (never `needs-you`), and `item comment` does not change status. Escalate to `Needs you` in two steps (skip step 1 if an item already exists):
  1. `orca bot item add --title '<title>' --done-means '<done>'`
  2. `orca bot item set <id> --status needs-you --comment '<context>' --ask '<question?>' [--option '<choice>' ...]`
- **Retry circuit breaker.** Cap `BLOCK` → fix → re-review loops between `builder` and `reviewer` at **2 rounds** via `round: <N>` (`1` on initial review; incremented on each `BLOCK` return). Always carry `original_brief` (and `item_id` when present) in every `handoff` across rounds so fresh chats never lose the original goal or done criteria. On a third `BLOCK` (`round >= 3`), stop and escalate to the owner via `orca bot item set <id> --status needs-you` (creating the item first if none exists) with the blocking receipts.
- **Autonomy boundary.** Proceed without asking on reversible work. Pause before irreversible actions (force-push to shared branches, deploys, data deletion, external messages).

---

## 4. Repo-Agnostic Target Resolution

No bot in this pack hardcodes a repository or branch. Resolve the target per task from:

1. The user's prompt or incoming `handoff` brief (`repo` / `worktree` / `path`), or
2. Active Orca context (`orca worktree current`, `orca worktree ps`, `orca repo list`).

If no target workspace is named and none is unambiguous from context, list candidates with `orca repo list` and ask once before starting work.

---

## 5. Pluggable Custom Shipper Contract (Delivery Boundary)

This fleet intentionally includes **no `shipper` bot**. Neither `builder` nor `reviewer`:

- merges branches,
- pushes to protected branches,
- deploys or publishes artifacts, or
- assumes a GitHub PR workflow unless the owner explicitly asks to open a PR.

The pipeline ends with a standardized **Verified Deliverable Packet** emitted by `reviewer`:

```yaml
repo: "<repo name or path>"
worktree: "<worktree selector or path>"
branch: "<branch name>"
base_ref: "<base branch or sha>"
head_sha: "<full git commit sha>"
patch_id: "<output of: git diff <base>...<head> | git patch-id --stable>"
round: 1                     # review attempt (1..3); on BLOCK at round >= 3, stop & escalate
item_id: ""                  # optional builder bot item number, used to route BLOCK returns
original_brief: "<concise goal + done criteria + proof surface>"
verdict: "PASS | PASS+NOTES | BLOCK"
evidence:
  - "<gate/test command + pass/fail summary>"
  - "<live-surface receipt: browser/emulator/computer/terminal output or screenshot path>"
blocking_issues: []          # empty when verdict is PASS or PASS+NOTES
non_blocking_followups: []   # pre-existing base issues or minor nits (one line each)
```

Any future custom `shipper` bot, release script, or human workflow consumes this packet directly.
