#!/usr/bin/env bash
# Deterministic half of the scaffold: copies the VERBATIM assets and the fixed doc
# templates into a target repo in one shot, so the model only writes the files that
# need judgment (SPEC, RULES, validate.sh, context.md, dev-map, skills SOPs, CI).
#
# Usage: scaffold.sh <target-dir> <project-name> [tools]
#   tools: comma-separated claude (default), codex, antigravity → workflow.yaml agent_tools;
#          none → agent_tools: [] (no sub-agents)
# Never clobbers: an existing file is skipped and reported (merge it by hand).
set -uo pipefail

[ $# -eq 2 ] || [ $# -eq 3 ] || { echo "usage: $0 <target-dir> <project-name> [claude,codex,antigravity | none]" >&2; exit 2; }
TOOLS="${3:-claude}"; [ "$TOOLS" != none ] || TOOLS=""
for t in $(printf '%s' "$TOOLS" | tr ',' ' '); do
  case "$t" in claude|codex|antigravity) ;; *) echo "unknown tool '$t' (claude, codex, antigravity, or none alone)" >&2; exit 2 ;; esac
done
SKILL="$(cd "$(dirname "$0")/.." && pwd)"
A="$SKILL/assets"
T="$1"; NAME="$2"
[ -d "$T" ] || { echo "target '$T' is not a directory" >&2; exit 2; }

fail=0; kept=0
put() {  # put <src> <dest-rel> [exec] — copy, filling {{PROJECT_NAME}}
  local dest="$T/$2"
  if [ -e "$dest" ]; then printf '  - skip   %s (exists)\n' "$2"; kept=1; return; fi
  mkdir -p "$(dirname "$dest")"
  # awk, not ${c//pat/$NAME}: bash 5.2's patsub_replacement turns '&' in the name
  # into the matched text. ENVIRON (not -v) so backslashes stay literal.
  PN="$NAME" awk '{ s = $0; out = ""
    while ((i = index(s, "{{PROJECT_NAME}}")) > 0) { out = out substr(s, 1, i - 1) ENVIRON["PN"]; s = substr(s, i + 16) }
    print out s }' "$1" > "$dest" || { printf '  ✗ write  %s\n' "$2"; fail=1; return; }
  [ "${3:-}" = exec ] && chmod +x "$dest"
  printf '  ✓ wrote  %s\n' "$2"
}

printf '=== Verbatim assets ===\n'
wf=harness/workflow/workflow.yaml; had_wf=0; [ -e "$T/$wf" ] && had_wf=1
put "$A/workflow.yaml" "$wf"
if [ "$had_wf" -eq 0 ] && [ "$TOOLS" != claude ]; then
  sed -E "s/^agent_tools: .*/agent_tools: [$(printf '%s' "$TOOLS" | sed 's/,/, /g')]/" "$T/$wf" > "$T/$wf.tmp" && mv "$T/$wf.tmp" "$T/$wf"
fi
for r in "$A"/roles/*.md; do put "$r" "harness/workflow/roles/$(basename "$r")"; done
put "$A/validate-workflow.sh" harness/validate-workflow.sh exec
put "$A/sync-agents.sh" harness/sync-agents.sh exec
put "$A/guard-artifact-write.sh" harness/guard-artifact-write.sh exec
put "$A/check-mockup.sh" harness/check-mockup.sh exec
put "$A/split-mockup.sh" harness/split-mockup.sh exec
put "$A/mockup-starter.html" harness/workflow/mockup-starter.html
verbatim_kept=$kept

printf '\n=== Fixed doc templates ===\n'
put "$A/templates/docs/task-board.md" docs/task-board.md
put "$A/templates/docs/resume.md" harness/skills/resume.md
if mkdir -p "$T/docs/tasks"; then printf '  ✓ dir    docs/tasks/\n'; else printf '  ✗ dir    docs/tasks/\n'; fail=1; fi

printf '\n=== Sub-agents ===\n'
bash "$T/harness/sync-agents.sh" | grep -E '✓|✗' || true
bash "$T/harness/sync-agents.sh" --check >/dev/null 2>&1 || { printf '  ✗ sync-agents.sh --check fails\n'; fail=1; }

printf '\n=== Version stamp ===\n'
stamp="$T/harness/workflow/.harness-version"
# The stamp is upgrade's 3-way merge base, so it must name the commit the verbatim
# assets actually came from — never overwrite one, never stamp over kept files.
if [ -e "$stamp" ]; then
  printf '  - skip   .harness-version (exists — upgrade owns rewriting it)\n'
elif [ "$verbatim_kept" -eq 1 ]; then
  printf '  - skip   existing verbatim assets were kept — HEAD would not be their base (upgrade will use 2-way diff)\n'
elif ! ref=$(bash "$SKILL/scripts/version.sh" current 2>&1); then
  printf '  - skip   %s (upgrade will use 2-way diff)\n' "$ref"
else
  printf '%s\n' "$ref" > "$stamp" && printf '  ✓ stamp  %s\n' "$ref"
fi

printf '\n=== Workflow sync ===\n'
if bash "$T/harness/validate-workflow.sh" >/dev/null 2>&1; then printf '  ✓ validate-workflow.sh passes\n'
else printf '  ✗ validate-workflow.sh fails — run it for details\n'; fail=1; fi

[ "$fail" -eq 0 ] && { printf '\nSCAFFOLD: OK\n'; exit 0; } || { printf '\nSCAFFOLD: FAIL\n'; exit 1; }
