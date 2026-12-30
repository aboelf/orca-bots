#!/usr/bin/env bash
set -euo pipefail

PACK_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILLS_SRC="${SKILLS_SRC:-${HOME}/.gemini/config/skills}"
COPY_BUNDLES=0
LINK_SOULS=0
WITH_RETRO_CRON=0
WITH_ARCH_CRON=0

for arg in "$@"; do
  case "$arg" in
    --copy-bundles)
      COPY_BUNDLES=1
      ;;
    --link-souls)
      LINK_SOULS=1
      ;;
    --with-retro-cron)
      WITH_RETRO_CRON=1
      ;;
    --with-arch-cron)
      WITH_ARCH_CRON=1
      ;;
    -h|--help)
      cat <<'EOF'
Usage: configure-orca-bots.sh [--copy-bundles | --link-souls] [--with-retro-cron] [--with-arch-cron]

Configures existing mattpocock 1+4 Orca bots (matt, mp-planner, mp-builder,
mp-reviewer, mp-retro) via `orca bot set` without binding any repository,
without creating a shipper bot, and without touching existing pstack bots.

Options:
  --copy-bundles     (Recommended for team sharing) For each existing bot under
                     ~/.orca/bots/<name>/, copy SOUL.md (as a regular file),
                     orca-mattpocock-adapter.md, and its mapped skills into
                     ~/.orca/bots/<name>/skills/ (excluding .magpie-library).
  --link-souls       (Local single-machine dev) Symlink SOUL.md to this pack's
                     bots/<name>/SOUL.md (backs up non-symlink SOUL.md once).
  --with-retro-cron  Create a weekly repo-agnostic automation for `mp-retro`
                     (Fridays 18:30 local time, results to chat).
  --with-arch-cron   Create a weekly repo-agnostic automation for `mp-retro`
                     (Sundays 10:00 local time, results to chat).
EOF
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 2
      ;;
  esac
done

if [[ "$COPY_BUNDLES" -eq 1 && "$LINK_SOULS" -eq 1 ]]; then
  echo "ERROR: Pass either --copy-bundles or --link-souls, not both." >&2
  exit 2
fi

if ! command -v orca >/dev/null 2>&1; then
  echo "ERROR: 'orca' CLI not found on PATH." >&2
  exit 1
fi

BOT_LIST_JSON="$(orca bot list --json)"

EXISTING_BOTS="$(python3 -c '
import json, sys
data = json.loads(sys.stdin.read())
bots = data.get("result", {}).get("bots", [])
for b in bots:
    name = b.get("name") or b.get("id") or ""
    if name:
        print(name)
' <<< "$BOT_LIST_JSON")"

bot_exists() {
  local target="$1"
  grep -Fxq "$target" <<< "$EXISTING_BOTS"
}

bot_skills() {
  case "$1" in
    matt)
      echo "ask-matt grill-me wait-what to-questionnaire teach"
      ;;
    mp-planner)
      echo "setup-matt-pocock-skills grill-with-docs grilling domain-modeling to-spec to-tickets triage wayfinder prototype research to-questionnaire wait-what handoff"
      ;;
    mp-builder)
      echo "implement implement-spec tdd diagnosing-bugs codebase-design wizard handoff"
      ;;
    mp-reviewer)
      echo "code-review pr codebase-design"
      ;;
    mp-retro)
      echo "retro improve-codebase-architecture codebase-design domain-modeling grilling writing-for-agents software-factory"
      ;;
    *)
      echo ""
      ;;
  esac
}

copy_bundle() {
  local name="$1"
  local soul_src="${PACK_ROOT}/bots/${name}/SOUL.md"
  local adapter_src="${PACK_ROOT}/adapters/orca-mattpocock-adapter.md"
  local dir="${HOME}/.orca/bots/${name}"
  local soul_dst="${dir}/SOUL.md"
  local adapter_dst="${dir}/orca-mattpocock-adapter.md"
  local skills_dst="${dir}/skills"

  if [[ ! -d "$dir" ]]; then
    echo "[WARN] Bot dir not found for '${name}': ${dir} (skipping copy)"
    return 0
  fi

  if [[ -L "$soul_dst" ]]; then
    rm "$soul_dst"
  elif [[ -e "$soul_dst" && ! -e "${soul_dst}.bak" ]]; then
    cp -p "$soul_dst" "${soul_dst}.bak"
    echo "[BAK]  Backed up existing ${soul_dst} -> ${soul_dst}.bak"
  fi
  cp "$soul_src" "$soul_dst"
  echo "[COPY] ${soul_dst}"

  if [[ -L "$adapter_dst" ]]; then
    rm "$adapter_dst"
  fi
  cp "$adapter_src" "$adapter_dst"
  echo "[COPY] ${adapter_dst}"

  if [[ -L "$skills_dst" ]]; then
    echo "ERROR: ${skills_dst} is a symlink; refusing to overwrite." >&2
    exit 1
  fi
  mkdir -p "$skills_dst"

  local skill
  local count=0
  for skill in $(bot_skills "$name"); do
    local src_dir="${SKILLS_SRC}/${skill}"
    local dst_dir="${skills_dst}/${skill}"
    if [[ ! -d "$src_dir" ]]; then
      echo "ERROR: Skill directory missing: ${src_dir}" >&2
      exit 1
    fi
    rm -rf "$dst_dir"
    mkdir -p "$dst_dir"
    cp -R "${src_dir}/." "$dst_dir/"
    find "$dst_dir" -name ".magpie-library" -delete
    count=$((count + 1))
  done
  echo "[COPY] Synced ${count} skills into ${skills_dst}/"
}

link_soul() {
  local name="$1"
  local src="${PACK_ROOT}/bots/${name}/SOUL.md"
  local dir="${HOME}/.orca/bots/${name}"
  local dst="${dir}/SOUL.md"

  if [[ ! -d "$dir" ]]; then
    echo "[WARN] Bot dir not found for '${name}': ${dir} (skipping symlink)"
    return 0
  fi
  if [[ -e "$dst" && ! -L "$dst" && ! -e "${dst}.bak" ]]; then
    cp -p "$dst" "${dst}.bak"
    echo "[BAK]  Backed up existing ${dst} -> ${dst}.bak"
  fi
  ln -sf "$src" "$dst"
  echo "[LINK] ${dst} -> ${src}"
}

configure_bot() {
  local name="$1"
  local code_work="$2"
  local questions="$3"
  local agent="$4"
  local model="$5"
  local effort="$6"
  local purpose="$7"
  local soul_path="${PACK_ROOT}/bots/${name}/SOUL.md"

  if bot_exists "$name"; then
    if [[ "$COPY_BUNDLES" -eq 1 ]]; then
      copy_bundle "$name"
    elif [[ "$LINK_SOULS" -eq 1 ]]; then
      link_soul "$name"
    fi
    echo "[SET] Configuring bot '${name}'..."
    orca bot set --bot "$name" --agent "$agent" --model "$model" --effort "$effort"
    if ! orca bot set --bot "$name" --code-work "$code_work" --questions "$questions"; then
      echo "[WARN] Orca restricted --code-work/--questions from this session for '${name}'."
      echo "       Set in Orca Settings for '${name}' (or run this script directly in your own shell):"
      echo "         Use worker agents         -> ${code_work}"
      echo "         Track tasks and questions -> ${questions}"
    fi
    echo "[OK]  Configured '${name}'. SOUL.md source: ${soul_path}"
  else
    cat <<EOF
[MISSING] Bot '${name}' does not exist in Orca yet.
  Create in Orca UI with:
    Name:    ${name}
    Purpose: ${purpose}
    SOUL.md: ${soul_path}
    Target config (re-run this script with --copy-bundles after creating):
      --code-work ${code_work} --questions ${questions} --agent ${agent} --model ${model} --effort ${effort}
EOF
  fi
  echo ""
}

echo "=== Configuring repo-agnostic mattpocock 1+4 Orca bots (shipper excluded) ==="
echo ""

configure_bot \
  "matt" "self" "needs-you" "antigravity" "claude-sonnet-5-5" "medium" \
  "Commander and ask-matt workflow router for the mattpocock Orca bot fleet; routes HITL alignment directly to mp-planner and orchestrates the AFK mp-builder -> mp-reviewer -> optional mp-retro pipeline without editing code or shipping."

configure_bot \
  "mp-planner" "self" "needs-you" "antigravity" "gemini-4-neon" "high" \
  "HITL alignment, domain modeling, spec/ticket slicing, wayfinder mapping, and issue triage bot; keeps the Smart Zone unbroken and hands sparse, agent-ready pointers back to matt without editing production code."

configure_bot \
  "mp-builder" "workers" "needs-you" "antigravity" "claude-opus-5-5" "high" \
  "TDD implementer, implement-spec task-graph orchestrator, and disciplined bug diagnostician; executes in isolated Orca worker worktrees and hands ready branches to mp-reviewer without merging to main or shipping."

configure_bot \
  "mp-reviewer" "workers" "needs-you" "antigravity" "gemini-4-neon" "high" \
  "Zero-edit independent reviewer that runs parallel Standards and Spec review axes plus deterministic checks and emits a Verified Deliverable Packet (and optional pr draft) without merging or shipping."

configure_bot \
  "mp-retro" "workers" "needs-you" "antigravity" "claude-sonnet-5-5" "medium" \
  "Environment retrospective and codebase architecture deepening bot; analyzes primary session logs, surveys hot spots for shallow modules, and proposes durable improvements without silently rewriting code or steering files."

if [[ "$WITH_RETRO_CRON" -eq 1 ]]; then
  if bot_exists "mp-retro"; then
    echo "[CRON] Creating weekly repo-agnostic automation 'mp-weekly-retro' (Fri 18:30)..."
    orca automations create \
      --name "mp-weekly-retro" \
      --bot mp-retro \
      --trigger weekly --day 5 --time 18:30 \
      --runs-in new --results-to chat \
      --prompt "Read ./skills/retro/SKILL.md and ./skills/writing-for-agents/SKILL.md. Use orca search to inspect this week's matt, mp-planner, mp-builder, and mp-reviewer sessions across all workspaces (especially retries, BLOCKs, and friction). Rank findings across all 7 retro categories, preferring deterministic checks over prose rules, and surface proposals via Needs you."
    echo "[OK]   Weekly retro automation created."
  else
    echo "[SKIP] --with-retro-cron requested, but bot 'mp-retro' does not exist yet."
  fi
fi

if [[ "$WITH_ARCH_CRON" -eq 1 ]]; then
  if bot_exists "mp-retro"; then
    echo "[CRON] Creating weekly repo-agnostic automation 'mp-weekly-arch-survey' (Sun 10:00)..."
    orca automations create \
      --name "mp-weekly-arch-survey" \
      --bot mp-retro \
      --trigger weekly --day 0 --time 10:00 \
      --runs-in new --results-to chat \
      --prompt "Read ./skills/improve-codebase-architecture/SKILL.md and ./skills/codebase-design/SKILL.md. Inspect recently active repos from orca repo list / git log --oneline hot spots, run the deletion test for deepening opportunities, write self-contained HTML reports to \$TMPDIR/architecture-review-<timestamp>.html, and share the report paths with top recommendations."
    echo "[OK]   Weekly architecture survey automation created."
  else
    echo "[SKIP] --with-arch-cron requested, but bot 'mp-retro' does not exist yet."
  fi
fi

echo "Done. No shipper bot, no repo-specific triggers, and no existing pstack bots were modified."
