#!/usr/bin/env bash
# Pre-tool hook for artifact-only roles (workflow.yaml artifact_only_roles): a
# file-writing tool may target docs/tasks/ only. Wired up by harness/sync-agents.sh.
# Usage: guard-artifact-write.sh [claude|codex|antigravity]   (hook JSON on stdin)
#   claude       installed on the guarded agents only; exit 2 blocks, stderr goes to the agent
#   codex        one project hook sees every session, so it acts only when agent_type is
#                a guarded role; exit 2 blocks
#   antigravity  installed on the guarded agents only; blocks with a JSON decision
#                (a non-zero exit there means "hook broke, let it through")
# Shell commands are not covered — QA must run the gate — so this stops the casual
# "I'll just fix it" edit, not a determined one; review catches the rest.
set -uo pipefail
tool="${1:-claude}"
here="$(cd "$(dirname "$0")/.." && pwd)"
root="${CLAUDE_PROJECT_DIR:-$here}"
[ "$tool" = claude ] || root=$here
real=$(cd "$root" && pwd -P)
input=$(cat | tr '\n' ' ')

deny() {
  if [ "$tool" = antigravity ]; then
    printf '{"decision":"deny","reason":"%s"}\n' "$(printf '%s' "$1" | tr -d '"\\')"; exit 0
  fi
  echo "$1" >&2; exit 2
}
# No jq dependency. field <name-regex> — first such JSON string value. Quotes inside a
# value are escaped (\"), so file content can't pose as a key.
field() { printf '%s' "$input" | grep -oE "\"($1)\"[[:space:]]*:[[:space:]]*\"([^\"\\\\]|\\\\.)*\"" | head -1 | sed -E 's/^"[^"]*"[[:space:]]*:[[:space:]]*"(.*)"$/\1/'; }

base=$root
case "$tool" in
  codex)
    role=$(field agent_type)
    grep -E '^artifact_only_roles:' "$here/harness/workflow/workflow.yaml" | sed -E 's/#.*//; s/.*\[(.*)\].*/\1/' \
      | tr ',' '\n' | sed -E 's/[[:space:]]//g' | grep -qxF -- "${role:-none}" || exit 0
    cwd=$(field cwd); base=${cwd:-$root}
    # A patch can touch several files. Lines starting with + or - are file content.
    paths=$(field command | awk '{ gsub(/\\n/, "\n"); print }' | grep -vE '^[+-]' \
      | sed -nE 's/.*\*\*\* (Add File|Update File|Delete File|Move to):[[:space:]]*(.*)$/\2/p') ;;
  antigravity) paths=$(field Path) ;;
  *)           paths=$(field 'file_path|notebook_path') ;;
esac
[ -n "$paths" ] || deny "guard: no file path in tool input — blocked"

while IFS= read -r path; do
  case "$path" in /*) ;; *) path="$base/$path" ;; esac
  case "/$path/" in */../*|*/./*) deny "guard: '$path' — relative segments not allowed" ;; esac
  case "$path" in
    "$root"/docs/tasks/*|"$real"/docs/tasks/*) ;;
    *) deny "guard: this role may write only under docs/tasks/ (tried: $path). Report the problem in your artifact; the developer owns code changes." ;;
  esac
done <<EOF
$paths
EOF
[ "$tool" = antigravity ] && echo '{"decision":"allow"}'
exit 0
