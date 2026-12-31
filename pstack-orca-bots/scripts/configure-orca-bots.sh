#!/usr/bin/env bash
set -euo pipefail

PACK_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_ROOT="$(cd "${PACK_ROOT}/.." && pwd)"
PSTACK_ROOT="${PSTACK_ROOT:-${REPO_ROOT}/vendor/pstack}"
COPY_BUNDLES=0
LINK_SOULS=0
WITH_COACH_CRON=0
DRY_RUN=0
TARGET_BOTS="triage builder reviewer coach"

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
    --dry-run)
      DRY_RUN=1
      ;;
    -h|--help)
      cat <<'EOF'
Usage: configure-orca-bots.sh [--copy-bundles | --link-souls] [--with-coach-cron] [--dry-run]

Configures existing pstack Orca bots (triage, builder, reviewer, coach) via
`orca bot set` without binding any repository and without creating a shipper bot.

Options:
  --copy-bundles     (Recommended for team sharing) For each existing bot under
                     ~/.orca/bots/<name>/, copy SOUL.md (as a regular file),
                     orca-harness-adapter.md, docs/harness/antigravity.md, and
                     its mapped pstack skills into ~/.orca/bots/<name>/skills/.
  --link-souls       (Local single-machine dev) Symlink SOUL.md to this pack's
                     bots/<name>/SOUL.md (backs up non-symlink SOUL.md once)
                     and still sync orca-harness-adapter.md,
                     docs/harness/antigravity.md, and mapped skills/.
  --with-coach-cron  Also create a repo-agnostic weekly automation for `coach`
                     (Fridays 18:00 local time, results to chat) if `coach` exists.
  --dry-run          Validate sources and print planned actions without modifying
                     ~/.orca/bots/ or calling `orca bot set`.

Environment:
  PSTACK_ROOT        Override pstack repo root. Defaults strictly to
                     <repo>/vendor/pstack (no global fallback).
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

if ! command -v python3 >/dev/null 2>&1; then
  echo "ERROR: 'python3' not found on PATH." >&2
  exit 1
fi

BOT_LIST_JSON="$(orca bot list --json)"

EXISTING_BOTS="$(python3 -c '
import json, sys
try:
    data = json.loads(sys.stdin.read())
except json.JSONDecodeError as exc:
    print(f"ERROR: Failed to parse `orca bot list --json`: {exc}", file=sys.stderr)
    sys.exit(1)
if data.get("ok") is False:
    err = data.get("error") or data
    print(f"ERROR: `orca bot list --json` failed: {err}", file=sys.stderr)
    sys.exit(1)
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
      echo "poteto-mode reframe sharpen unslop how why blast-radius architect arena interrogate in-your-own-words principle-model-the-domain principle-foundational-thinking principle-exhaust-the-design-space principle-sequence-verifiable-units principle-prove-it-works principle-redesign-from-first-principles principle-separate-before-serializing-shared-state principle-laziness-protocol"
      ;;
    builder)
      echo "poteto-mode architect arena interrogate tdd no-comments unslop technical-writing benchmark-checklist figure-it-out show-me-your-work in-your-own-words why principle-model-the-domain principle-sequence-verifiable-units principle-prove-it-works principle-guard-the-context-window principle-fix-root-causes principle-foundational-thinking principle-laziness-protocol principle-redesign-from-first-principles principle-subtract-before-you-add principle-migrate-callers-then-delete-legacy-apis principle-minimize-reader-load principle-build-the-lever principle-separate-before-serializing-shared-state principle-encode-lessons-in-structure principle-never-block-on-the-human"
      ;;
    reviewer)
      echo "poteto-mode swarm interrogate arena no-comments blast-radius benchmark-checklist architect how why unslop in-your-own-words principle-prove-it-works principle-test-behavior-not-implementation principle-fix-root-causes principle-redesign-from-first-principles principle-separate-before-serializing-shared-state principle-laziness-protocol"
      ;;
    coach)
      echo "poteto-mode reflect correct automate-me create-verification-skill maintain-verification-skill unslop arena principle-encode-lessons-in-structure principle-laziness-protocol principle-prove-it-works principle-redesign-from-first-principles principle-separate-before-serializing-shared-state"
      ;;
    *)
      echo ""
      ;;
  esac
}

preflight_copy_bundles() {
  local adapter_src="${PACK_ROOT}/adapters/orca-harness-adapter.md"
  local harness_src="${PSTACK_ROOT}/docs/harness/antigravity.md"
  local skills_src="${PSTACK_ROOT}/skills"
  local has_error=0
  local missing_skills=""
  local checked_skills=""
  local resolved_count=0
  local name soul_src dir skills_dst skill

  if [[ ! -f "$adapter_src" ]]; then
    echo "ERROR: Adapter doc missing: ${adapter_src}" >&2
    has_error=1
  fi
  if [[ ! -f "$harness_src" ]]; then
    echo "ERROR: Harness doc missing: ${harness_src}" >&2
    has_error=1
  fi

  for name in $TARGET_BOTS; do
    bot_exists "$name" || continue
    soul_src="${PACK_ROOT}/bots/${name}/SOUL.md"
    dir="${HOME}/.orca/bots/${name}"
    skills_dst="${dir}/skills"

    if [[ ! -f "$soul_src" ]]; then
      echo "ERROR: SOUL.md missing for '${name}': ${soul_src}" >&2
      has_error=1
    fi
    if [[ ! -d "$dir" ]]; then
      continue
    fi
    if [[ -L "$skills_dst" ]]; then
      echo "ERROR: ${skills_dst} is a symlink; refusing to overwrite." >&2
      has_error=1
    fi

    for skill in $(bot_skills "$name"); do
      if grep -Fxq "$skill" <<< "$checked_skills"; then
        continue
      fi
      checked_skills="${checked_skills}${skill}"$'\n'
      if [[ -d "${skills_src}/${skill}" ]]; then
        resolved_count=$((resolved_count + 1))
      else
        missing_skills="${missing_skills}${skill}"$'\n'
        has_error=1
      fi
    done
  done

  if [[ -n "$missing_skills" ]]; then
    echo "ERROR: Missing required skill directories under ${skills_src} (no bot files were modified):" >&2
    while IFS= read -r skill; do
      [[ -n "$skill" ]] && echo "  - ${skill}" >&2
    done <<< "$missing_skills"
    echo "Fix: clone backnotprop/pstack into ${REPO_ROOT}/vendor/pstack or pass PSTACK_ROOT=/path/to/pstack:" >&2
    echo "  git clone https://github.com/backnotprop/pstack \"${REPO_ROOT}/vendor/pstack\"" >&2
  fi

  if [[ "$has_error" -ne 0 ]]; then
    exit 1
  fi

  if [[ "$resolved_count" -gt 0 ]]; then
    echo "[SRC]  Resolved ${resolved_count} unique skills from ${skills_src}"
    echo ""
  fi
}

sync_support_files() {
  local name="$1"
  local adapter_src="${PACK_ROOT}/adapters/orca-harness-adapter.md"
  local harness_src="${PSTACK_ROOT}/docs/harness/antigravity.md"
  local skills_src="${PSTACK_ROOT}/skills"
  local dir="${HOME}/.orca/bots/${name}"
  local adapter_dst="${dir}/orca-harness-adapter.md"
  local harness_dst="${dir}/docs/harness/antigravity.md"
  local skills_dst="${dir}/skills"
  local mapped_skills
  mapped_skills="$(bot_skills "$name")"

  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[DRY-RUN] Would copy ${adapter_src} -> ${adapter_dst}"
    echo "[DRY-RUN] Would copy ${harness_src} -> ${harness_dst}"
    local skill count=0 existing entry
    for skill in $mapped_skills; do
      count=$((count + 1))
    done
    echo "[DRY-RUN] Would sync ${count} skills into ${skills_dst}/"
    if [[ -d "$skills_dst" ]]; then
      for entry in "${skills_dst}"/*; do
        [[ -e "$entry" || -L "$entry" ]] || continue
        existing="$(basename "$entry")"
        if [[ " ${mapped_skills} " != *" ${existing} "* ]]; then
          echo "[DRY-RUN] Would prune stale skill dir ${entry}"
        fi
      done
    fi
    return 0
  fi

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

  mkdir -p "$skills_dst"

  local skill count=0
  for skill in $mapped_skills; do
    local src_dir="${skills_src}/${skill}"
    local dst_dir="${skills_dst}/${skill}"
    rm -rf "$dst_dir"
    mkdir -p "$dst_dir"
    cp -R "${src_dir}/." "$dst_dir/"
    find "$dst_dir" \( -name ".magpie-library" -o -name ".DS_Store" \) -delete
    count=$((count + 1))
  done
  echo "[COPY] Synced ${count} skills into ${skills_dst}/"

  local entry existing
  for entry in "${skills_dst}"/*; do
    [[ -e "$entry" || -L "$entry" ]] || continue
    existing="$(basename "$entry")"
    if [[ " ${mapped_skills} " != *" ${existing} "* ]]; then
      rm -rf "$entry"
      echo "[PRUNE] Removed stale skill dir ${entry}"
    fi
  done
}

copy_bundle() {
  local name="$1"
  local soul_src="${PACK_ROOT}/bots/${name}/SOUL.md"
  local dir="${HOME}/.orca/bots/${name}"
  local soul_dst="${dir}/SOUL.md"

  if [[ ! -d "$dir" ]]; then
    echo "[WARN] Bot dir not found for '${name}': ${dir} (skipping copy)"
    return 0
  fi

  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[DRY-RUN] Would copy ${soul_src} -> ${soul_dst}"
  else
    if [[ -L "$soul_dst" ]]; then
      rm "$soul_dst"
    elif [[ -e "$soul_dst" && ! -e "${soul_dst}.bak" ]]; then
      cp -p "$soul_dst" "${soul_dst}.bak"
      echo "[BAK]  Backed up existing ${soul_dst} -> ${soul_dst}.bak"
    fi
    cp "$soul_src" "$soul_dst"
    echo "[COPY] ${soul_dst}"
  fi

  sync_support_files "$name"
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
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[DRY-RUN] Would symlink ${dst} -> ${src}"
  else
    if [[ -e "$dst" && ! -L "$dst" && ! -e "${dst}.bak" ]]; then
      cp -p "$dst" "${dst}.bak"
      echo "[BAK]  Backed up existing ${dst} -> ${dst}.bak"
    fi
    ln -sf "$src" "$dst"
    echo "[LINK] ${dst} -> ${src}"
  fi

  sync_support_files "$name"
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
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo "[DRY-RUN] Would run: orca bot set --bot ${name} --agent ${agent} --model ${model} --effort ${effort}"
      echo "[DRY-RUN] Would run: orca bot set --bot ${name} --code-work ${code_work} --questions ${questions}"
    else
      echo "[SET] Configuring bot '${name}'..."
      orca bot set --bot "$name" --agent "$agent" --model "$model" --effort "$effort"
      if ! orca bot set --bot "$name" --code-work "$code_work" --questions "$questions"; then
        echo "[WARN] Orca restricted --code-work/--questions from this session for '${name}'."
        echo "       Set in Orca Settings for '${name}' (or run this script directly in your own shell):"
        echo "         Use worker agents         -> ${code_work}"
        echo "         Track tasks and questions -> ${questions}"
      fi
      echo "[OK]  Configured '${name}'. SOUL.md source: ${soul_path}"
    fi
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

if [[ "$COPY_BUNDLES" -eq 1 || "$LINK_SOULS" -eq 1 ]]; then
  preflight_copy_bundles
fi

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
    EXISTING_CRON_ID="$(orca automations list --json | python3 -c '
import json, sys
try:
    data = json.loads(sys.stdin.read())
except json.JSONDecodeError as exc:
    print(f"ERROR: Failed to parse `orca automations list --json`: {exc}", file=sys.stderr)
    sys.exit(1)
if data.get("ok") is False:
    err = data.get("error") or data
    print(f"ERROR: `orca automations list --json` failed: {err}", file=sys.stderr)
    sys.exit(1)
res = data.get("result", {})
entries = list(res.get("automations") or []) + list(res.get("items") or [])
for entry in entries:
    if isinstance(entry, dict) and entry.get("name") == "pstack-weekly-reflect":
        print(entry.get("id") or "existing")
        break
')"
    if [[ -n "$EXISTING_CRON_ID" ]]; then
      if [[ "$DRY_RUN" -eq 1 ]]; then
        echo "[DRY-RUN] Weekly coach automation 'pstack-weekly-reflect' already exists (id: ${EXISTING_CRON_ID}); would skip creation."
      else
        echo "[OK]   Weekly coach automation 'pstack-weekly-reflect' already exists (id: ${EXISTING_CRON_ID}); skipping creation."
      fi
    elif [[ "$DRY_RUN" -eq 1 ]]; then
      echo "[DRY-RUN] Would create weekly automation 'pstack-weekly-reflect' (Fri 18:00)"
    else
      echo "[CRON] Creating weekly repo-agnostic automation for 'coach' (Fri 18:00)..."
      orca automations create \
        --name "pstack-weekly-reflect" \
        --bot coach \
        --trigger weekly --day 5 --time 18:00 \
        --runs-in new --results-to chat \
        --prompt "First run orca search --index-status --json. If enabled, use orca search to review this week's failed, retried, or BLOCKed bot/worker runs across all workspaces; otherwise tell the owner to enable Settings -> Agent Session History in Orca and fall back to orca bot item list --all, orca worktree ps, and memory/ notes. Follow pstack reflect + principle-encode-lessons-in-structure to propose durable verification skills, lint/check rules, or minimal SOUL.md/adapter diffs under <repo>/pstack-orca-bots/ via Needs you (orca bot item add if needed, then orca bot item set <id> --status needs-you --comment '...' --ask '...')."
      echo "[OK]   Weekly coach automation created."
    fi
  else
    echo "[SKIP] --with-coach-cron requested, but bot 'coach' does not exist yet."
  fi
fi

echo "Done. No shipper bot and no repo-specific triggers were created."
