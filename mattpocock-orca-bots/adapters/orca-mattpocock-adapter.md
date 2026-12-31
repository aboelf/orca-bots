# Orca Harness Adapter for `mattpocock/skills`

> Shared runtime contract for the 1+4 `mattpocock` Orca bot fleet (`matt`, `mp-planner`, `mp-builder`, `mp-reviewer`, `mp-retro`).
> Primary skill root: `./skills/` inside each bot home folder (synced from `<repo>/vendor/mattpocock-skills/skills/`).
> Each bot folder bundles its own copy of `./orca-mattpocock-adapter.md` and its mapped `./skills/<skill>/SKILL.md` directories so folders can be synced directly to teammates without symlinks or user-specific paths.

This fleet coexists independently with `pstack-orca-bots` (`triage`, `builder`, `reviewer`, `coach`). Do not assume or invoke `pstack` bots unless the owner asks.

---

## 1. Skill Loading Contract

Many `mattpocock/skills` workflows are user-invoked (`disable-model-invocation: true`) and do **not** auto-appear in Antigravity's active skill list—including `ask-matt`, `grill-with-docs`, `to-spec`, `to-tickets`, `implement`, `implement-spec`, `triage`, `wayfinder`, `retro`, `improve-codebase-architecture`, `setup-matt-pocock-skills`, `handoff`, `grill-me`, `to-questionnaire`, `wait-what`, `teach`, and `software-factory`.

**Rule:** Before running any `mattpocock` workflow, read `./skills/<skill>/SKILL.md` plus any sibling reference docs it links to. Follow the skill file directly rather than reciting steps from memory.

---

## 2. 1+4 Hub-and-Spoke Communication Rules

- **No polling.** Rely on Orca's automatic wake when messages or replies arrive. Never use `--type status` to wake a bot.
- **AFK delegation (`matt` → `mp-builder` / `mp-reviewer` / `mp-retro`).** Use:
  ```bash
  orca orchestration send --to bot:<name> --type question --chat new --subject '<task>' --body-file <path>
  ```
  The specialist works autonomously and answers with:
  ```bash
  orca orchestration reply --id <msg_id> --body-file <path>
  ```
  The reply wakes `matt` to advance the pipeline.
- **HITL handoff (`matt` → `mp-planner`, or interactive `mp-retro` grilling).** Do **not** relay multi-turn interviews through `matt` (a telephone game destroys the unbroken Smart Zone). Use:
  ```bash
  orca orchestration send --to bot:mp-planner --type handoff --chat new --subject '<topic>' --body '<sparse pointers>'
  ```
  Then tell the owner to continue directly in `mp-planner`'s new chat. When the owner approves the spec/tickets (or agent-ready brief), `mp-planner` hands sparse pointers back to `bot:matt` via `--type handoff`.
- **Standalone use.** Any specialist bot may also be messaged directly by the owner; when not woken by a `--type question`, hand off downstream via `--type handoff --chat new` (carrying `round: <N>`, starting at `1`) or report directly to the owner.
- **Sparse context pointers only.** Pass repo path, branch/worktree selector, spec/ticket paths or issue IDs, `GLOSSARY.md` / `docs/adr/` paths, commit SHAs (`fixed_point`, `head_sha`), and `round`. Do not paste full diffs or docs that live in the repo.
- **Human escalation & irreversible gates.** Record decisions, open questions, or irreversible-action approvals with `orca bot item add` / `orca bot item comment` (`Needs you`).
- **Retry circuit breaker.** Cap `BLOCK` → fix → re-review loops at **2 rounds** per spec or ticket run (whether orchestrated by `matt` or standalone `mp-builder` ↔ `mp-reviewer` handoffs via `round: 1..3`). On a third `BLOCK` (`round >= 3`), stop and escalate to the owner via `orca bot item add` (`Needs you`) with the blocking receipts.

---

## 3. Model Presets & Worker Delegation

Verified model presets on this host (via `orca agent models`):

| Bot | `--code-work` | `--questions` | `--agent` | `--model` | `--effort` | Role |
| --- | --- | --- | --- | --- | --- | --- |
| `matt` | `self` | `needs-you` | `antigravity` | `claude-sonnet-5-5` | `medium` | Commander & `ask-matt` router |
| `mp-planner` | `self` | `needs-you` | `antigravity` | `gemini-4-neon` | `high` | HITL alignment, domain model, wayfinder, triage |
| `mp-builder` | `workers` | `needs-you` | `antigravity` | `claude-opus-5-5` | `high` | TDD implementer, `implement-spec`, bug diagnosis |
| `mp-reviewer` | `workers` | `needs-you` | `antigravity` | `gemini-4-neon` | `high` | Zero-edit two-axis review (cross-vendor vs Opus) |
| `mp-retro` | `workers` | `needs-you` | `antigravity` | `claude-sonnet-5-5` | `medium` | Environment retro & architecture deepening survey |

Delegation paths:

| Work type | Command / Tool |
| --- | --- |
| Quick read-only lookup inside current workspace | `invoke_subagent` (`TypeName: "research"`) |
| Isolated code edits, per-ticket frontier, merger, `prototype/<name>`, `research/<name>` | `orca orchestration worker-start --environment local --worktree new-child` |
| Parallel read-only verification (`Standards` / `Spec` axes) | `orca orchestration worker-start --environment local --worktree <selector>` |

---

## 4. Repo-Agnostic Target & Issue Tracker Resolution

No bot hardcodes a repository, branch, or tracker. Per task:

1. Resolve target repo/worktree from the prompt, incoming brief, or `orca worktree current` / `orca worktree ps` / `orca repo list`. If ambiguous, list candidates and ask once.
2. Read `<repo>/docs/agents/issue-tracker.md`, `triage-labels.md`, and `domain.md` (and `GLOSSARY.md` / `GLOSSARY-MAP.md` / `docs/adr/`) when present.
3. If unconfigured:
   - In **HITL planning** (`mp-planner`), offer `setup-matt-pocock-skills`.
   - In **AFK execution** or lightweight solo work, default to the local-markdown tracker convention:
     - Spec: `.scratch/<feature-slug>/spec.md`
     - Tickets: `.scratch/<feature-slug>/issues/<NN>-<slug>.md` (one file per ticket)
     - Wayfinder map: `.scratch/<effort>/map.md`

---

## 5. Delivery Boundary (Shipper-Free) & Verified Deliverable Packet

No bot in this fleet merges to protected/main branches, deploys, publishes artifacts, or opens PRs unless the owner explicitly asks. The pipeline ends at `mp-reviewer`'s standardized **Verified Deliverable Packet**:

```yaml
repo: "<repo name or path>"
worktree: "<worktree selector or path>"
branch: "<branch name>"
fixed_point: "<base branch, tag, or commit sha>"
head_sha: "<full git commit sha>"
patch_id: "<output of: git diff --merge-base <fixed_point> | git patch-id --stable>"
spec_source: "<issue ref, spec path, or 'none'>"
round: 1                     # review attempt (1..3); on BLOCK at round >= 3, stop & escalate
verdict: "PASS | PASS+NOTES | BLOCK"
standards_axis:
  hard_violations: []        # documented repo rule breaches (cite file + rule)
  smell_heuristics: []       # Fowler baseline judgement calls (name + hunk)
spec_axis:
  missing_or_partial: []     # quote spec line
  scope_creep: []            # unrequested behavior in diff
  wrong_implementation: []   # quote spec line
checks_evidence:
  - "<build/typecheck/lint/test command + pass/fail summary>"
blocking_issues: []          # empty when verdict is PASS or PASS+NOTES
non_blocking_followups: []   # pre-existing issues or judgement nits (one line each)
pr_draft_path: null          # optional markdown path drafted with the `pr` skill
```

Any future custom `shipper`, PR workflow, or human release step consumes this packet directly.
