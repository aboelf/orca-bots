#!/usr/bin/env bash
set -euo pipefail

PACK_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PSTACK_ROOT="${PSTACK_ROOT:-${HOME}/.gemini/config/plugins/pstack}"
COPY_BUNDLES=0
LINK_SOULS=0
WITH_COACH_CRON=0

for arg in "$@"; do
  case "$arg" in
    --copy-bundles)
      COPY_BUNDLES=1
      ;;
    --link-souls)
      LINK_SOULS=1
      ;;
    --with-coach-cron)
      WITH_COACH_CRON=1
      ;;
    -h|--help)
      cat <<'EOF'
Usage: configure-orca-bots.sh [--copy-bundles | --link-souls] [--with-coach-cron]

Configures existing pstack Orca bots (triage, builder, reviewer, coach) via
`orca bot set` without binding any repository and without creating a shipper bot.

Options:
  --copy-bundles     (Recommended for team sharing) For each existing bot under
                     ~/.orca/bots/<name>/, copy SOUL.md (as a regular file),
                     orca-harness-adapter.md, docs/harness/antigravity.md, and
                     its mapped pstack skills into ~/.orca/bots/<name>/skills/.
  --link-souls       (Local single-machine dev) Symlink SOUL.md to this pack's
                     bots/<name>/SOUL.md (backs up non-symlink SOUL.md once).
  --with-coach-cron  Also create a repo-agnostic weekly automation for `coach`
                     (Fridays 18:00 local time, results to chat) if `coach` exists.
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
    triage)
      echo "poteto-mode reframe sharpen unslop how why blast-radius architect arena interrogate principle-model-the-domain principle-foundational-thinking"
      ;;
    builder)
      echo "poteto-mode architect arena tdd no-comments unslop technical-writing benchmark-checklist principle-model-the-domain principle-sequence-verifiable-units principle-prove-it-works principle-guard-the-context-window principle-fix-root-causes"
      ;;
    reviewer)
      echo "poteto-mode swarm interrogate no-comments blast-radius benchmark-checklist principle-prove-it-works principle-test-behavior-not-implementation"
      ;;
    coach)
      echo "poteto-mode reflect correct automate-me create-verification-skill maintain-verification-skill unslop principle-encode-lessons-in-structure principle-laziness-protocol"
      ;;
    *)
      echo ""
      ;;
  esac
}

copy_bundle() {
  local name="$1"
  local soul_src="${PACK_ROOT}/bots/${name}/SOUL.md"
  local adapter_src="${PACK_ROOT}/adapters/orca-harness-adapter.md"
  local harness_src="${PSTACK_ROOT}/docs/harness/antigravity.md"
  local skills_src="${PSTACK_ROOT}/skills"
  local dir="${HOME}/.orca/bots/${name}"
  local soul_dst="${dir}/SOUL.md"
  local adapter_dst="${dir}/orca-harness-adapter.md"
  local harness_dst="${dir}/docs/harness/antigravity.md"
  local skills_dst="${dir}/skills"

  if [[ ! -d "$dir" ]]; then
    echo "[WARN] Bot dir not found for '${name}': ${dir} (skipping copy)"
    return 0
  fi
  if [[ ! -f "$harness_src" ]]; then
    echo "ERROR: Harness doc missing: ${harness_src}" >&2
    exit 1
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

  mkdir -p "$(dirname "$harness_dst")"
  if [[ -L "$harness_dst" ]]; then
    rm "$harness_dst"
  fi
  cp "$harness_src" "$harness_dst"
  echo "[COPY] ${harness_dst}"

  if [[ -L "$skills_dst" ]]; then
    echo "ERROR: ${skills_dst} is a symlink; refusing to overwrite." >&2
    exit 1
  fi
  mkdir -p "$skills_dst"

  local skill
  local count=0
  for skill in $(bot_skills "$name"); do
    local src_dir="${skills_src}/${skill}"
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

echo "=== Configuring repo-agnostic pstack Orca bots (shipper excluded) ==="
echo ""

configure_bot \
  "triage" "self" "needs-you" "antigravity" "gemini-4-neon" "high" \
  "Read-only intake, problem-reframing, codebase investigation, and architecture scoping bot for any Orca workspace; produces checkable Task Briefs for builder without editing production branches."

configure_bot \
  "builder" "workers" "needs-you" "antigravity" "claude-opus-5-5" "high" \
  "Implementation lead and poteto-mode orchestrator that decomposes tasks, delegates code edits to isolated Orca workers, self-verifies on the matching surface, and hands off ready branches to reviewer without shipping or merging."

configure_bot \
  "reviewer" "workers" "needs-you" "antigravity" "gemini-4-neon" "high" \
  "Independent verification and adversarial review bot with zero business-code edit authority; runs parallel gate, live-surface, and cross-vendor checks and emits a standardized Verified Deliverable Packet."

configure_bot \
  "coach" "workers" "needs-you" "antigravity" "claude-sonnet-5-5" "medium" \
  "Meta-improvement and reflection bot that mines recent Orca bot and worker sessions for repeated friction and converts recurring lessons into durable skills, checks, lint rules, or minimal SOUL.md updates."

if [[ "$WITH_COACH_CRON" -eq 1 ]]; then
  if bot_exists "coach"; then
    echo "[CRON] Creating weekly repo-agnostic automation for 'coach' (Fri 18:00)..."
    orca automations create \
      --name "pstack-weekly-reflect" \
      --bot coach \
      --trigger weekly --day 5 --time 18:00 \
      --runs-in new --results-to chat \
      --prompt "Use orca search to review this week's failed, retried, or BLOCKed bot/worker runs across all workspaces. Follow pstack reflect + principle-encode-lessons-in-structure to propose durable verification skills, lint/check rules, or minimal SOUL.md diffs via Needs you."
    echo "[OK]   Weekly coach automation created."
  else
    echo "[SKIP] --with-coach-cron requested, but bot 'coach' does not exist yet."
  fi
fi

echo "Done. No shipper bot and no repo-specific triggers were created."
