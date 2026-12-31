#!/usr/bin/env bash
# Self-gate for the harness-init skill: the skill's own "done = this exits 0".
# Runs the deterministic machinery (scaffold.sh, validate-workflow.sh, the
# validate.sh template) against throwaway repos and asserts both the PASS and the
# FAIL paths — a gate that never fails proves nothing.
#
# Categories: A syntax · B scaffold behavior · C workflow gate · D validate.sh
# template · E sub-agents + write guard · F mockup gate · G docs ↔ files ·
# H plugin packaging + stamps.
# Same conventions as the gates it ships: set -uo pipefail without -e,
# [[:space:]] not \s, no GNU-only flags (CI runs Linux + macOS).
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

fail=0
ok()  { printf '  ✓ %s\n' "$1"; }
bad() { printf '  ✗ %s\n' "$1"; fail=1; }
# expect <pass|fail> <label> <cmd…> — run quietly, assert the exit status.
expect() {
  local want=$1 label=$2; shift 2
  if "$@" >/dev/null 2>&1; then got=pass; else got=fail; fi
  [ "$got" = "$want" ] && ok "$label" || bad "$label (expected $want, got $got)"
}
# edit <file> <sed-expr> — portable in-place sed (BSD and GNU disagree on -i).
edit() { sed -E "$2" "$1" > "$1.tmp" && mv "$1.tmp" "$1"; }
# fresh <dir> [name] — a new scaffold to mutate.
fresh() { mkdir -p "$1" && bash scripts/scaffold.sh "$1" "${2:-demo}" >/dev/null 2>&1; }

printf '=== A. Syntax ===\n'
for f in scripts/*.sh assets/*.sh assets/templates/validate.sh.template harness/validate.sh; do
  expect pass "bash -n $f" bash -n "$f"
done

printf '\n=== B. scaffold.sh ===\n'
name='R&D \1 "Tool"'
expect pass "fresh scaffold exits 0" fresh "$TMP/b1" "$name"
for p in harness/workflow/workflow.yaml harness/validate-workflow.sh docs/task-board.md \
         harness/skills/resume.md docs/tasks harness/check-mockup.sh harness/split-mockup.sh harness/workflow/mockup-starter.html; do
  [ -e "$TMP/b1/$p" ] && ok "wrote $p" || bad "missing $p"
done
[ -x "$TMP/b1/harness/validate-workflow.sh" ] && ok "validate-workflow.sh is executable" || bad "validate-workflow.sh not executable"
[ -x "$TMP/b1/harness/check-mockup.sh" ] && ok "check-mockup.sh is executable" || bad "check-mockup.sh not executable"
n_roles=$(ls "$TMP/b1/harness/workflow/roles" | wc -l | tr -d ' ')
[ "$n_roles" = "$(ls assets/roles | wc -l | tr -d ' ')" ] && ok "all $n_roles roles copied" || bad "roles copied: $n_roles"
grep -qF "# Task Board — $name" "$TMP/b1/docs/task-board.md" \
  && ok "project name substituted literally (& \\1 \")" || bad "project name mangled: $(head -1 "$TMP/b1/docs/task-board.md")"
grep -rq '{{PROJECT_NAME}}' "$TMP/b1" && bad "{{PROJECT_NAME}} left unfilled" || ok "no {{PROJECT_NAME}} left"
cmp -s assets/workflow.yaml "$TMP/b1/harness/workflow/workflow.yaml" && ok "workflow.yaml copied verbatim" || bad "workflow.yaml altered in copy"

echo keep-me > "$TMP/b1/harness/workflow/.harness-version"
echo local-edit > "$TMP/b1/docs/task-board.md"
expect pass "re-run on a scaffolded repo exits 0" bash scripts/scaffold.sh "$TMP/b1" demo
[ "$(cat "$TMP/b1/harness/workflow/.harness-version")" = keep-me ] && ok "existing stamp not clobbered" || bad "stamp clobbered"
[ "$(cat "$TMP/b1/docs/task-board.md")" = local-edit ] && ok "existing file not clobbered" || bad "task-board clobbered"

mkdir -p "$TMP/b2/harness/workflow" && echo 'version: 0' > "$TMP/b2/harness/workflow/workflow.yaml"
bash scripts/scaffold.sh "$TMP/b2" demo >/dev/null 2>&1
[ -e "$TMP/b2/harness/workflow/.harness-version" ] && bad "stamped over a kept verbatim asset" || ok "no stamp when a verbatim asset was kept"
expect fail "bad target dir exits non-zero" bash scripts/scaffold.sh "$TMP/nope" demo

printf '\n=== C. validate-workflow.sh ===\n'
fresh "$TMP/c0"; expect pass "pristine workflow passes" bash "$TMP/c0/harness/validate-workflow.sh"
# mutate <label> <file-rel> <sed-expr> — each mutation must make the gate FAIL.
mutate() {
  local d="$TMP/c$((++mi))"; fresh "$d"; edit "$d/$2" "$3"
  expect fail "rejects: $1" bash "$d/harness/validate-workflow.sh"
}
mi=0
mutate "undefined stage in a track"   harness/workflow/workflow.yaml 's/^  fast: \[mockup\?, spec,/  fast: [mockup?, spek,/'
mutate "undefined optional stage"     harness/workflow/workflow.yaml 's/^  fast: \[mockup\?,/  fast: [mokup?,/'
mutate "bad rollback to mockup"       harness/workflow/workflow.yaml 's/to: mockup/to: mokup/'
mutate "bad rollback target"          harness/workflow/workflow.yaml 's/to: design/to: desgin/'
mutate "bad next target"              harness/workflow/workflow.yaml 's/next: done$/next: dnoe/'
mutate "tier yaml↔contract drift"     harness/workflow/workflow.yaml 's/^  code-reviewer: medium/  code-reviewer: heavy/'
mutate "tier with no tier_models"     harness/workflow/workflow.yaml 's/^  pm: light/  pm: featherweight/'
mutate "contract missing ## Reads"    harness/workflow/roles/developer.md 's/^## Reads/## Inputs/'
mutate "produces not in contract"     harness/workflow/roles/qa-tester.md 's/qa-report\.md/qa.md/g'
d="$TMP/c$((++mi))"; fresh "$d"; cp assets/roles/pm.md "$d/harness/workflow/roles/ghost.md"
expect fail "rejects: orphan contract" bash "$d/harness/validate-workflow.sh"
d="$TMP/c$((++mi))"; fresh "$d"; rm "$d/harness/check-mockup.sh"
expect fail "rejects: mockup stage without check-mockup.sh" bash "$d/harness/validate-workflow.sh"

printf '\n=== D. validate.sh template ===\n'
d="$TMP/d1"; fresh "$d"; cp assets/templates/validate.sh.template "$d/harness/validate.sh"
expect fail "raw template FAILS (vacuous PASS impossible)" bash "$d/harness/validate.sh"
expect fail "raw template FAILS --static too" bash "$d/harness/validate.sh" --static
# Fill it minimally: drop placeholder lines, put one real check in every category.
edit "$d/harness/validate.sh" '/\{\{/d; s/^([[:space:]]*)wired (A|B|B2|C)$/\1ok "\2 check"; wired \2/'
expect pass "filled template passes (full)"     bash "$d/harness/validate.sh"
expect pass "filled template passes --no-boot"  bash "$d/harness/validate.sh" --no-boot
expect pass "filled template passes --static"   bash "$d/harness/validate.sh" --static
expect fail "unknown argument is rejected"      bash "$d/harness/validate.sh" --bogus
# Test scope + reuse. b_scope <label> <want> [args…] — which B header did the gate
# print? want: reused | all | affected | none.
b_scope() {
  local label=$1 want=$2 got; shift 2
  got=$(bash "$d/harness/validate.sh" "$@" 2>&1 | sed -nE 's/^=== B\. Tests \(([a-z]+).*/\1/p' | head -1)
  [ "$got" = "$want" ] && ok "$label" || bad "$label (expected B $want, got ${got:-no B header})"
}
gq() { git -C "$d" -c user.name=t -c user.email=t@t "$@" >/dev/null 2>&1; }
gq init -q; gq add -A; gq commit -q -m base; base=$(git -C "$d" rev-parse HEAD)
# Affected selection — falls back to the whole suite whenever it can't be sure.
b_scope "no --base → whole suite"                          all --no-boot
b_scope "--base, nothing changed → no tests affected"      none --no-boot --base "$base"
mkdir -p "$d/src"; echo c > "$d/src/feature-c.ts"; gq add -A; gq commit -q -m c
b_scope "committed code change → affected since base"      affected --no-boot --base "$base"
HARNESS_BASE=$base b_scope "HARNESS_BASE env → affected"   affected --no-boot
echo u > "$d/src/untracked.ts"
out=$(bash "$d/harness/validate.sh" --no-boot --base "$base" 2>&1)
printf '%s\n' "$out" | grep -q 'changed: src/untracked.ts' \
  && ok "untracked files count as changed" || bad "untracked file missed by the affected scope"
b_scope "--all overrides the base"                         all --no-boot --base "$base" --all
b_scope "unknown base → whole suite"                       all --no-boot --base deadbeef
echo lock > "$d/pnpm-lock.yaml"
b_scope "shared input (lockfile) → whole suite"            all --no-boot --base "$base"
rm "$d/pnpm-lock.yaml"
expect fail "--base without a commit is rejected"          bash "$d/harness/validate.sh" --base
# Reuse: QA's full gate reuses dev's passing run while the code is byte-identical;
# task artifacts don't count, code edits and --fresh do.
bash "$d/harness/validate.sh" --no-boot --base "$base" >/dev/null 2>&1
b_scope "after a passing --no-boot → full gate reuses B"   reused --base "$base"
mkdir -p "$d/docs/tasks/T-001"; echo report > "$d/docs/tasks/T-001/qa-report.md"
b_scope "a task artifact written → still reused"           reused --base "$base"
b_scope "--fresh → suite re-runs"                          affected --fresh --base "$base"
echo edit >> "$d/src/feature-c.ts"
b_scope "a code edit → suite re-runs"                      affected --base "$base"
[ -z "$(git -C "$d" diff --cached --name-only)" ] && ok "tree hash leaves the real index untouched" || bad "tree hash staged files"
printf '# SPEC — {{PROJECT_NAME}}\n' > "$d/SPEC.md"
expect fail "placeholder left in SPEC.md fails the gate" bash "$d/harness/validate.sh" --static
rm "$d/SPEC.md"; edit "$d/harness/validate.sh" 's/^ok "C check"; wired C$/wired C/'
expect fail "an empty category fails the gate" bash "$d/harness/validate.sh" --static

printf '\n=== E. Sub-agents (.claude/agents) ===\n'
d="$TMP/f1"; fresh "$d"
n_agents=$(ls "$d/.claude/agents" | wc -l | tr -d ' ')
[ "$n_agents" = "$(( $(ls assets/roles | wc -l) - 1 ))" ] && ok "one agent per role except pm ($n_agents)" || bad "agents rendered: $n_agents"
[ ! -e "$d/.claude/agents/pm.md" ] && ok "no pm agent (PM is the main session)" || bad "pm.md rendered"
grep -q '^model: opus$' "$d/.claude/agents/developer.md" && ok "developer → heavy → opus" || bad "developer model wrong"
grep -q '^model: sonnet$' "$d/.claude/agents/code-reviewer.md" && ok "code-reviewer → medium → sonnet" || bad "code-reviewer model wrong"
grep -q '^model: opus$' "$d/.claude/agents/ux-designer.md" && ok "ux-designer → heavy → opus" || bad "ux-designer model wrong"
for r in requirements-analyst solution-architect ux-designer code-reviewer qa-tester; do
  grep -q 'guard-artifact-write.sh' "$d/.claude/agents/$r.md" && ok "$r has the write guard" || bad "$r missing the write guard"
done
grep -q 'hooks:' "$d/.claude/agents/developer.md" && bad "developer is guarded (it owns code)" || ok "developer unguarded"
# guard <want> <path> — feed the hook a Write call, as Claude Code would.
guard() {
  local want=$1 p=$2
  printf '{"tool_name":"Write","tool_input":{"file_path":"%s","content":"x"}}' "$p" \
    | CLAUDE_PROJECT_DIR="$d" bash "$d/harness/guard-artifact-write.sh" >/dev/null 2>&1
  local rc=$?; { [ "$want" = allow ] && [ $rc -eq 0 ]; } || { [ "$want" = block ] && [ $rc -eq 2 ]; } \
    && ok "guard ${want}s ${p#$d/}" || bad "guard on ${p#$d/}: exit $rc, wanted $want"
}
guard allow "$d/docs/tasks/T-001/review.md"
guard allow "docs/tasks/T-001/qa-report.md"
guard block "$d/src/app.ts"
guard block "$d/SPEC.md"
guard block "$d/docs/tasks/../src/escape.ts"
expect pass "pristine agents pass --check" bash "$d/harness/sync-agents.sh" --check
edit "$d/harness/workflow/workflow.yaml" 's/^  heavy: opus/  heavy: fable/'
expect fail "tier_models change without re-sync fails the workflow gate" bash "$d/harness/validate-workflow.sh"
expect pass "re-sync fixes it" bash "$d/harness/sync-agents.sh"
grep -q '^model: fable$' "$d/.claude/agents/developer.md" && ok "re-sync rendered the new model" || bad "re-sync left old model"
edit "$d/.claude/agents/qa-tester.md" 's/^model: .*/model: haiku/'
expect fail "hand-edited agent file is caught" bash "$d/harness/sync-agents.sh" --check
bash "$d/harness/sync-agents.sh" >/dev/null 2>&1
expect pass "re-sync restores it" bash "$d/harness/sync-agents.sh" --check
printf -- '---\nname: developer\n---\nmine\n' > "$d/.claude/agents/developer.md"
expect fail "user's own same-named agent is not overwritten" bash "$d/harness/sync-agents.sh"
grep -q '^mine$' "$d/.claude/agents/developer.md" && ok "user agent left intact" || bad "user agent overwritten"

printf '\n=== E2. Codex + Antigravity ===\n'
expect fail "scaffold rejects an unknown tool" bash scripts/scaffold.sh "$TMP/f1" demo cursor
[ ! -e "$TMP/f1/.codex" ] && [ ! -e "$TMP/f1/.agents" ] && ok "claude-only scaffold writes no other tool's files" || bad "claude-only scaffold leaked other tools' files"
d="$TMP/f2"; mkdir -p "$d"
expect pass "scaffold for all three tools" bash scripts/scaffold.sh "$d" demo claude,codex,antigravity
expect pass "all three pass --check" bash "$d/harness/sync-agents.sh" --check
python3 - "$d" <<'PY' && ok "codex agents: valid TOML, tier models, contract pointer" || bad "codex agents malformed"
import sys, glob, os
try: import tomllib
except ImportError: sys.exit(0)  # python < 3.11 (stock macOS): the other checks still run
fs = glob.glob(sys.argv[1] + "/.codex/agents/*.toml"); assert len(fs) == 6
for f in fs:
    a = tomllib.load(open(f, "rb")); r = os.path.basename(f)[:-5]
    assert a["name"] == r and a["model"].startswith("gpt-") and f"roles/{r}.md" in a["developer_instructions"]
PY
expect pass "hook files are valid JSON" python3 -c 'import json,sys; [json.load(open(p)) for p in sys.argv[1:]]' "$d/.codex/hooks.json" "$d/.agents/harness-guard/hooks.json"
grep -q '^hooks: \["../harness-guard"\]$' "$d/.agents/agents/qa-tester.md" && ! grep -q '^hooks:' "$d/.agents/agents/developer.md" \
  && ok "antigravity: judges guarded, developer not" || bad "antigravity guard wiring wrong"
grep -q '"write_file"' "$d/.agents/agents/developer.md" && ok "antigravity agents list write tools" || bad "antigravity agents are read-only"
# cguard <want> <agent_type> <patch, \n-escaped> — an apply_patch call as Codex sends it.
cguard() {
  local want=$1 role=$2 rc
  printf '{"agent_type":"%s","cwd":"%s","tool_name":"apply_patch","tool_input":{"command":"*** Begin Patch\\n%s\\n*** End Patch"}}' "$role" "$d" "$3" \
    | bash "$d/harness/guard-artifact-write.sh" codex >/dev/null 2>&1; rc=$?
  [ "$rc" = "$([ "$want" = allow ] && echo 0 || echo 2)" ] && ok "codex guard ${want}s $role: $3" || bad "codex guard $role '$3': exit $rc, wanted $want"
}
cguard allow code-reviewer '*** Add File: docs/tasks/T-001/review.md\n+ok'
cguard allow code-reviewer '*** Add File: docs/tasks/T-001/review.md\n+*** Update File: src/app.ts'
cguard block code-reviewer '*** Update File: src/app.ts\n+x'
cguard block qa-tester     '*** Add File: docs/tasks/T-001/a.md\n+ok\n*** Delete File: src/app.ts'
cguard block qa-tester     '*** Update File: docs/tasks/T-001/a.md\n*** Move to: src/app.ts'
cguard block code-reviewer '*** Add File: docs/tasks/../../src/a.ts\n+x'
cguard block code-reviewer 'no file header'
cguard allow developer     '*** Update File: src/app.ts\n+x'
cguard allow ''            '*** Update File: src/app.ts\n+x'
# aguard <want> <path> — Antigravity: a JSON decision, always exit 0 (non-zero fails open).
aguard() {
  local got; got=$(printf '{"toolCall":{"args":{"Content":"\\"Path\\":\\"docs/tasks/x\\"","Path":"%s"},"name":"write_file"}}' "$2" \
    | bash "$d/harness/guard-artifact-write.sh" antigravity \
    | python3 -c 'import json,sys; print(json.load(sys.stdin)["decision"])' 2>/dev/null)
  [ "$got" = "$1" ] && ok "antigravity guard: $1 ${2#$d/}" || bad "antigravity guard on ${2#$d/}: '$got', wanted $1"
}
aguard allow "$d/docs/tasks/T-001/review.md"
aguard deny  "$d/src/app.ts"
aguard deny  "$d/docs/tasks/../src/app.ts"
printf '{"hooks":{}}\n' > "$d/.codex/hooks.json"
expect fail "a codex hooks.json without the guard fails the gate" bash "$d/harness/validate-workflow.sh"
expect fail "sync does not overwrite the user's hooks.json" bash "$d/harness/sync-agents.sh"
[ "$(cat "$d/.codex/hooks.json")" = '{"hooks":{}}' ] && ok "user hooks.json left intact" || bad "user hooks.json overwritten"
edit "$d/harness/workflow/workflow.yaml" 's/^agent_tools: .*/agent_tools: [claude]/'
expect fail "agents of a dropped tool are drift" bash "$d/harness/sync-agents.sh" --check
expect pass "re-sync removes them" bash "$d/harness/sync-agents.sh"
ls "$d/.codex/agents"/*.toml >/dev/null 2>&1 && bad "dropped tool's agents remain" || ok "dropped tool's agents gone"
edit "$d/harness/workflow/workflow.yaml" 's/^agent_tools: .*/agent_tools: []/'
expect fail "agent_tools: [] with agents still on disk is drift" bash "$d/harness/sync-agents.sh" --check
expect pass "re-sync removes every generated agent" bash "$d/harness/sync-agents.sh"
[ -z "$(ls "$d/.claude/agents")" ] && ok "no agents left" || bad "agents left with agent_tools: []"
expect pass "workflow gate passes without sub-agents" bash "$d/harness/validate-workflow.sh"
d="$TMP/f3"; mkdir -p "$d"
expect pass "scaffold none" bash scripts/scaffold.sh "$d" demo none
grep -q '^agent_tools: \[\]' "$d/harness/workflow/workflow.yaml" && [ ! -e "$d/.claude" ] && [ ! -e "$d/.codex" ] && [ ! -e "$d/.agents" ] \
  && ok "scaffold none: agent_tools: [], no agent files" || bad "scaffold none left agent files or the wrong agent_tools"
expect fail "scaffold rejects none mixed with a tool" bash scripts/scaffold.sh "$d" demo none,claude
edit "$d/harness/workflow/workflow.yaml" '/^agent_tools:/d'; bash "$d/harness/sync-agents.sh" >/dev/null 2>&1
expect pass "no agent_tools line (pre-2.7 workflow) → claude" bash "$d/harness/sync-agents.sh" --check

printf '\n=== F. check-mockup.sh ===\n'
d="$TMP/g1"; fresh "$d"; mk="$d/docs/tasks/T-001/mockup.html"; sp="$d/docs/tasks/T-001/spec.md"
mkdir -p "$d/docs/tasks/T-001" "$d/docs/personas"
echo '# Persona — Field technician' > "$d/docs/personas/field-technician.md"
expect pass "no mockups yet → PASS" bash "$d/harness/check-mockup.sh"
cp assets/mockup-starter.html "$mk"
# Mockup-first: at the mockup stage there is no spec yet.
expect pass "starter, no spec yet (mockup stage) passes" bash "$d/harness/check-mockup.sh" "$d/docs/tasks/T-001"
for m in "mk-bar" "mk-head" "mk-help" "mk-panel" "window.mockup" "addShortcut" "data-title=" "data-desc="; do
  grep -qF -- "$m" assets/mockup-starter.html && ok "starter ships review layer: $m" || bad "starter lost review layer piece: $m"
done
expect pass "workflow gate passes with a valid mockup" bash "$d/harness/validate-workflow.sh"
# mock <label> <sed-expr> — each mutation of the starter must FAIL the checker.
mock() {
  edit_to() { sed -E "$1" assets/mockup-starter.html > "$mk"; }
  edit_to "$2"; expect fail "rejects: $1" bash "$d/harness/check-mockup.sh" "$d/docs/tasks/T-001"
}
mock "external script (CDN)"          's#<title>#<script src="https://cdn.example/x.js"></script><title>#'
mock "protocol-relative stylesheet"   's#<title>#<link rel="stylesheet" href="//fonts.example/f.css"><title>#'
mock "data-goto to no screen"         's#data-goto="signoff"#data-goto="sign-off"#'
mock "unreachable screen"             's#data-goto="done"#data-goto="jobs"#'
mock "duplicate screen id"            's#data-screen="done"#data-screen="job"#'
mock "no screens"                     's#data-screen=#data-view=#g'
mock "persona with no docs/personas/" 's#content="field-technician"#content="dispatcher"#'
mock "no persona meta"                's#<meta name="persona"[^>]*>##'
sed -E 's#<h1>Today#<!-- <a data-goto="ghost"></a> --><h1>Today#' assets/mockup-starter.html > "$mk"
expect pass "markup in comments is ignored" bash "$d/harness/check-mockup.sh" "$d/docs/tasks/T-001"
sed -E 's#data-goto="done"#data-goto="jobs"#' assets/mockup-starter.html > "$mk"
expect fail "workflow gate fails on a broken docs/tasks mockup" bash "$d/harness/validate-workflow.sh"

# Trace: once the spec exists, every AC names its screens and every screen is covered.
cp assets/mockup-starter.html "$mk"
spec_ok='- AC-1 next job one tap away [screen: jobs, job]\n- AC-2 sign-off required to close [screen: `signoff`, done]\n- AC-3 server rejects closed jobs [non-visual]\n\nTest plan: AC-1 → jobs.test, AC-3 → close.test\n'
printf -- "$spec_ok" > "$sp"
expect pass "spec traced to every screen passes" bash "$d/harness/check-mockup.sh" "$d/docs/tasks/T-001"
# trace <label> <sed-expr on the spec> — each must FAIL.
trace() { printf -- "$spec_ok" | sed -E "$2" > "$sp"; expect fail "rejects: $1" bash "$d/harness/check-mockup.sh" "$d/docs/tasks/T-001"; }
trace "AC with no screen tag"         's# \[non-visual\]##'
trace "AC traced to a missing screen" 's#\[screen: jobs, job\]#[screen: jobs, job, history]#'
trace "approved screen left uncovered" 's#, done\]#]#'
printf -- "$spec_ok" > "$sp"; mv "$sp" "$d/docs/tasks/T-001/design.md"
expect pass "design.md (full track) is traced too" bash "$d/harness/check-mockup.sh" "$d/docs/tasks/T-001"
rm "$d/docs/tasks/T-001/design.md"

# Init's v1 mockup traces against SPEC.md.
mkdir -p "$d/docs/mockups"; cp assets/mockup-starter.html "$d/docs/mockups/index.html"
expect pass "docs/mockups/index.html before SPEC passes" bash "$d/harness/check-mockup.sh" "$d/docs/mockups/index.html"
printf -- '## §8\n- AC-1 jobs listed [screen: jobs]\n' > "$d/SPEC.md"
expect fail "rejects: v1 mockup screens uncovered by SPEC §8" bash "$d/harness/check-mockup.sh" "$d/docs/mockups/index.html"
expect fail "workflow gate scans docs/mockups/" bash "$d/harness/validate-workflow.sh"
printf -- "$spec_ok" > "$d/SPEC.md"
expect pass "v1 mockup traced by SPEC §8 passes" bash "$d/harness/check-mockup.sh"
rm -r "$d/SPEC.md" "$d/docs/mockups"

# Legacy (pre-mockup-first): criteria tagged in the markup still check the old way.
sed -E 's#<title>#<meta name="ac-non-visual" content="AC-3"><title>#; s#class="banner">#class="banner" data-ac="AC-2">#; s#data-goto="job">#data-goto="job" data-ac="AC-1">#' \
  assets/mockup-starter.html > "$mk"
printf -- '- AC-1 next job\n- AC-2 offline state\n- AC-3 server rule\n' > "$sp"
expect pass "legacy data-ac mockup still passes" bash "$d/harness/check-mockup.sh" "$d/docs/tasks/T-001"
printf -- '- AC-1 next job\n- AC-2 offline state\n- AC-3 server rule\n- AC-4 new\n' > "$sp"
expect fail "rejects: legacy AC neither shown nor declared" bash "$d/harness/check-mockup.sh" "$d/docs/tasks/T-001"
rm "$sp"
expect fail "rejects: legacy mockup with no spec" bash "$d/harness/check-mockup.sh" "$d/docs/tasks/T-001"
grep -q 'data-ac' assets/mockup-starter.html && bad "starter still tags criteria (mockup comes before the spec)" || ok "starter carries no AC tags"
grep -qE '\{\{[A-Z0-9_]+\}\}' assets/mockup-starter.html && bad "starter has a {{…}} placeholder (fails project gates' section 0)" || ok "starter has no {{…}} placeholder"

printf '\n=== F2. split-mockup.sh (per-persona files) ===\n'
d="$TMP/s1"; fresh "$d"; t="$d/docs/tasks/T-002"; mkdir -p "$t" "$d/docs/personas"
printf '# Persona — Field technician\n\n**Device + viewport:** phone  ·  mockup `data-device`: phone\n' > "$d/docs/personas/field-technician.md"
printf '# Persona — Site contact\n\n**Device + viewport:** office PC  ·  mockup `data-device`: tablet\n' > "$d/docs/personas/site-contact.md"
cp assets/mockup-starter.html "$t/mockup.html"
expect pass "untagged mockup: nothing to split" bash "$d/harness/split-mockup.sh" "$t/mockup.html"
[ -e "$t/mockup-field-technician.html" ] && bad "split an untagged mockup" || ok "untagged mockup left as one file"
# Two personas; the site contact's path is sign-off → done. ‹ (multibyte) sits next to a
# pruned data-goto on the signoff screen — the case that once corrupted output.
split_src='s#content="field-technician"#content="field-technician site-contact"#; s#(data-screen="(jobs|job)")#\1 data-personas="field-technician"#; s#(data-screen="(signoff|done)")#\1 data-personas="field-technician site-contact"#; s#<h1>Customer sign-off#<h1>✍️ Customer sign-off#'
sed -E "$split_src" assets/mockup-starter.html > "$t/mockup.html"
expect pass "split two personas" bash "$d/harness/split-mockup.sh" "$t/mockup.html"
sc="$t/mockup-site-contact.html"; ft="$t/mockup-field-technician.html"
[ -f "$sc" ] && [ -f "$ft" ] && ok "wrote mockup-<slug>.html per persona" || bad "per-persona files missing"
grep -qF 'content="All screens=mockup.html; Field technician=mockup-field-technician.html; Site contact=mockup-site-contact.html"' "$t/mockup.html" \
  && ok "source links all files (labels from persona docs)" || bad "source mockup-files meta wrong: $(grep -o '<meta name="mockup-files"[^>]*>' "$t/mockup.html")"
cmp -s <(grep -o '<meta name="mockup-files"[^>]*>' "$t/mockup.html") <(grep -o '<meta name="mockup-files"[^>]*>' "$sc") \
  && ok "persona file carries the same mockup-files meta" || bad "mockup-files meta differs in $sc"
grep -q '<meta name="persona" content="site-contact">' "$sc" && ok "persona meta = the slug" || bad "persona meta not narrowed"
grep -q '<body data-device="tablet">' "$sc" && ok "viewport from the persona doc" || bad "data-device not taken from persona doc"
grep -q '<title>.* · Site contact</title>' "$sc" && ok "title names the persona" || bad "title not suffixed"
grep -q 'data-goto="job"' "$sc" && bad "link to a screen the persona lacks kept" || ok "links to missing screens unwired"
grep -q 'data-goto="done"' "$sc" && ok "links to kept screens kept" || bad "kept link dropped"
iconv -f UTF-8 -t UTF-8 "$sc" >/dev/null 2>&1 && ok "output is valid UTF-8" || bad "output corrupted (invalid UTF-8)"
out=$(bash "$d/harness/check-mockup.sh" "$sc" 2>&1)   # captured: grep -q in a pipe trips pipefail
case "$out" in *"2 screens, start = signoff"*) ok "persona file: 2 screens, starts at signoff" ;; *) bad "persona file screens/start wrong" ;; esac
grep -q '^<!-- GENERATED by harness/split-mockup.sh from mockup.html' "$sc" && ok "marked GENERATED" || bad "no GENERATED marker"
expect pass "check-mockup passes source + persona files" bash "$d/harness/check-mockup.sh"
expect pass "split --check passes after a split" bash "$d/harness/split-mockup.sh" --check
cp "$sc" "$TMP/sc.before"; bash "$d/harness/split-mockup.sh" >/dev/null 2>&1
cmp -s "$sc" "$TMP/sc.before" && ok "re-split is idempotent" || bad "re-split changed output"
expect pass "workflow gate passes with split mockups" bash "$d/harness/validate-workflow.sh"
# Trace runs on the source only: a persona file lacks screens the spec cites.
printf -- '- AC-1 jobs [screen: jobs, job]\n- AC-2 sign-off [screen: signoff, done]\n' > "$t/spec.md"
expect pass "spec traced: source + persona files pass" bash "$d/harness/check-mockup.sh"
rm "$t/spec.md"
edit "$t/mockup.html" 's#Customer sign-off#Customer signature#'
expect fail "rejects: source edited, persona files stale (--check)" bash "$d/harness/split-mockup.sh" --check
expect fail "workflow gate fails on stale persona files" bash "$d/harness/validate-workflow.sh"
expect pass "re-split fixes it" bash "$d/harness/split-mockup.sh"
edit "$sc" 's#Customer signature#Hand-edited#'
expect fail "rejects: hand-edited persona file" bash "$d/harness/split-mockup.sh" --check
bash "$d/harness/split-mockup.sh" >/dev/null 2>&1
expect fail "rejects: splitting a generated file" bash "$d/harness/split-mockup.sh" "$sc"
sed -E "$split_src"'; s#data-personas="field-technician"#data-personas="dispatcher"#' assets/mockup-starter.html > "$t/mockup.html"
expect fail "rejects: data-personas names an unlisted persona" bash "$d/harness/split-mockup.sh" "$t/mockup.html"
sed -E "$split_src"'; s#content="field-technician site-contact"#content="field-technician site-contact dispatcher"#' assets/mockup-starter.html > "$t/mockup.html"
printf '# Persona — Dispatcher\n' > "$d/docs/personas/dispatcher.md"
expect fail "rejects: a listed persona with no screens" bash "$d/harness/split-mockup.sh" "$t/mockup.html"
d="$TMP/s2"; fresh "$d"; rm "$d/harness/split-mockup.sh"
expect fail "rejects: mockup stage without split-mockup.sh" bash "$d/harness/validate-workflow.sh"

printf '\n=== F3. Pre-approved commands (.claude/settings.json) ===\n'
st=assets/templates/settings.json.template
expect pass "$st is valid JSON" python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$st"
# Every script the model runs needs its allow rule; the guard is a hook, never run by hand.
for s in validate.sh $(cd assets && ls *.sh); do
  [ "$s" = guard-artifact-write.sh ] && continue
  grep -qF "\"Bash(bash harness/$s:*)\"" "$st" && ok "allow rule for harness/$s" || bad "no allow rule for harness/$s in $st"
  grep -qF "\"harness/$s\"" assets/templates/codex.rules.template && ok "codex rule for harness/$s" || bad "no codex rule for harness/$s"
done
# A rule matches one command text, so shipped docs must invoke scripts one way only:
# `bash harness/<x>.sh …` — never ./, a bare path with args, a cd, a chain or a pipe.
drift=$(grep -rnE '`(\./[a-z]|(harness/)?[a-z-]+\.sh -|harness/[a-z-]+\.sh [a-z<]|cd [A-Za-z0-9./~$"][^`]*&&|[^`]*\.sh[^`]*(&&|[|]))' \
  assets/roles assets/workflow.yaml assets/templates/docs skills/init/SKILL.md 2>/dev/null)
[ -z "$drift" ] && ok "shipped docs invoke harness scripts as \`bash harness/<x>.sh\`" \
  || bad "harness script invoked in a form the allow rules miss: $drift"

printf '\n=== G. Docs ↔ files ===\n'
for p in $(grep -oE '(assets|scripts|references)/[A-Za-z0-9_./-]+' skills/init/SKILL.md README.md | cut -d: -f2 \
           | sed -E 's/[.,)]+$//' | sort -u); do
  case "$p" in *'*'*) continue ;; scripts/init.sh) continue ;; esac  # init.sh: generated in the target project
  [ -e "$p" ] && ok "referenced path exists: $p" || bad "SKILL/README reference missing: $p"
done

printf '\n=== H. Plugin packaging + version stamps ===\n'
for j in .claude-plugin/plugin.json .claude-plugin/marketplace.json plugin.json; do
  expect pass "$j is valid JSON" python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$j"
done
ver=$(python3 -c 'import json; print(json.load(open(".claude-plugin/plugin.json")).get("version",""))' 2>/dev/null)
printf '%s' "$ver" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$' && ok "plugin.json version is semver ($ver)" || bad "plugin.json version not semver: '$ver'"
[ "$(python3 -c 'import json; print(json.load(open("plugin.json"))["version"])' 2>/dev/null)" = "$ver" ] \
  && ok "plugin.json (Codex, Antigravity) has the same version" || bad "root plugin.json version differs from .claude-plugin/plugin.json ($ver)"
python3 - <<'PY' && ok "marketplace lists harness at ./, no duplicate version" || bad "marketplace.json entry wrong (source ./, no version — plugin.json owns it)"
import json; m = json.load(open(".claude-plugin/marketplace.json"))
e = [p for p in m["plugins"] if p["name"] == "harness"]
assert len(e) == 1 and e[0]["source"] in ("./", ".") and "version" not in e[0]
PY
[ -f skills/init/SKILL.md ] && grep -q '^name: init$' skills/init/SKILL.md && ok "skill at skills/init (→ /harness:init)" || bad "skills/init/SKILL.md missing or misnamed"
[ ! -e SKILL.md ] && ok "no root SKILL.md (would shadow the skills/ layout)" || bad "root SKILL.md present"
if command -v claude >/dev/null 2>&1; then
  expect pass "claude plugin validate --strict ." claude plugin validate --strict .
else bad "claude CLI not on PATH — needed for plugin validate (npm i -g @anthropic-ai/claude-code)"; fi
# A release tag must name exactly what a cache copy of that version contains.
if git rev-parse -q --verify "refs/tags/v$ver" >/dev/null; then
  git diff --quiet "v$ver" -- skills assets scripts references .claude-plugin plugin.json \
    && ok "shipped files unchanged since v$ver" \
    || bad "shipped files changed since tag v$ver — bump version in plugin.json"
else ok "v$ver not tagged yet (CI tags it on main)"; fi

# Stamps: a dev clone stamps its SHA; a cache copy (no .git) stamps v<version>.
head=$(git rev-parse HEAD)
d="$TMP/g1"; fresh "$d"
if [ -z "$(git status --porcelain assets)" ]; then
  [ "$(cat "$d/harness/workflow/.harness-version" 2>/dev/null)" = "$head" ] && ok "clone install stamps HEAD SHA" || bad "clone stamp: $(cat "$d/harness/workflow/.harness-version" 2>/dev/null)"
else ok "assets/ dirty locally — SHA stamp check runs on a clean tree"; fi
cache="$TMP/cache/cs4dev/harness/$ver"; mkdir -p "$cache"
git archive HEAD | tar -x -C "$cache"
cp -R assets scripts .claude-plugin "$cache"/   # working-tree copy, like an install would be
d="$TMP/g2"; mkdir -p "$d"; bash "$cache/scripts/scaffold.sh" "$d" demo >/dev/null 2>&1
[ "$(cat "$d/harness/workflow/.harness-version" 2>/dev/null)" = "v$ver" ] && ok "cache install stamps v$ver" || bad "cache stamp: $(cat "$d/harness/workflow/.harness-version" 2>/dev/null)"
mkdir -p "$TMP/dotfiles/nested" && git -C "$TMP/dotfiles" init -q && cp -R "$cache"/. "$TMP/dotfiles/nested"/
[ "$(bash "$TMP/dotfiles/nested/scripts/version.sh" current 2>/dev/null)" = "v$ver" ] \
  && ok "copy nested in an unrelated repo still stamps v$ver" || bad "nested copy stamped a foreign repo's HEAD"

# Bases: resolve a SHA locally, a SHA and a tag remotely (file:// stands in for GitHub).
expect pass "base <HEAD> from local checkout" bash scripts/version.sh base "$head" "$TMP/base1"
cmp -s "$TMP/base1/assets/workflow.yaml" <(git show HEAD:assets/workflow.yaml) && ok "local base content = HEAD" || bad "local base content differs"
git clone -q --bare "$ROOT" "$TMP/remote.git" && git -C "$TMP/remote.git" tag v0.0.0-test "$head"
export HARNESS_REPO="file://$TMP/remote.git"
expect pass "base <SHA> fetched remotely by a cache copy" bash "$cache/scripts/version.sh" base "$head" "$TMP/base2"
expect pass "base <tag> fetched remotely by a cache copy" bash "$cache/scripts/version.sh" base v0.0.0-test "$TMP/base3"
cmp -s "$TMP/base3/assets/workflow.yaml" <(git show HEAD:assets/workflow.yaml) && ok "fetched base content = tagged commit" || bad "fetched base content differs"
expect fail "unknown ref fails (→ 2-way fallback)" bash "$cache/scripts/version.sh" base v99.0.0 "$TMP/base4"
unset HARNESS_REPO

printf '\n'
if [ "$fail" -eq 0 ]; then printf 'SELF-GATE: PASS\n'; exit 0
else printf 'SELF-GATE: FAIL\n'; exit 1; fi
