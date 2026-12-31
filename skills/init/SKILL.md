---
name: init
description: >
  Scaffold a Level-3 Harness Engineering setup into
  any project: frozen SPEC, RULES, skills/SOPs, master validation gate,
  three-track multi-agent workflow (solo: main session + gate, for trivial
  changes; fast — the DEFAULT: spec→dev→review∥qa; full — explicit triggers
  only: design→dev→review∥qa; UI tasks prepend persona→mockup) with role contracts, a one-boot-per-task gate
  split, and a workflow-sync gate. GUI projects are mockup-first: personas,
  then an interactive static-HTML mockup built as the persona (e.g. a field
  technician on a work-order app) that the human iterates on and approves
  before anything real exists — at init before SPEC is frozen or any stack is
  installed, and on every UI task before spec/design/code.
  Stack resolution: invocation argument (/harness:init web
  app, Fastify + React) → scan of an existing repo (detect, confirm) → for empty
  repos, RECOMMEND 2-3 stacks for the human to pick. Commands, gate checks, and
  SOPs derive from that, then the scope/correctness/acceptance interview. Use
  when the user says "harness this project", "set up a harness", "harness-first",
  or invokes /harness:init [project type + stack]. Also upgrades an already-
  harnessed project to the skill's current workflow/role assets: "upgrade the
  harness", /harness:init upgrade.
---

# harness-init — scaffold a Level-3 harness

## Which tool is running this
This skill runs in Claude Code, Codex and Antigravity. The text below uses Claude Code's
names; on another tool, substitute from your column.

The plugin root is `${CLAUDE_PLUGIN_ROOT}`. If that still reads as an unexpanded variable
(Codex, Antigravity), the plugin root is two directories above this SKILL.md: write that
absolute path in every command below.

| | Claude Code | Codex | Antigravity |
|---|---|---|---|
| invoke | `/harness:init …` | `$harness:init …` | ask for "harness init …" |
| `<tools>`, the scaffold argument | `claude` | `codex` | `antigravity` |
| AskUserQuestion | that tool | your user-input tool, else ask in chat and wait | `ask_question` |
| index file | `CLAUDE.md` | `AGENTS.md` | `AGENTS.md` |
| role agents | `.claude/agents/*.md` | `.codex/agents/*.toml` | `.agents/agents/*.md` |
| pre-approved commands | `.claude/settings.json` | `.codex/rules/harness.rules` | no project file: see 3a item 9 |
| restart, keep the chat | `claude --continue` | `codex resume` | `agy --continue` |

Ask whether teammates use another of these tools. If so pass a comma-separated list
(`claude,codex`) and produce each tool's files. With both index files, `AGENTS.md` holds
the content and `CLAUDE.md` is the single line `@AGENTS.md`.

**No sub-agents.** When the human wants none (or the tool can't run them), pass `none` as
`<tools>`: it writes `agent_tools: []`, and the main session plays each role in turn
(`roles/pm.md`, "No sub-agents"). Still write the index file and allow rules for the tool
in use. Sub-agents stay the default; say what is lost: independent review, per-role
models, the write guard. Skip step 4's restart, there are no agents to load.

Codex keeps `.codex/` and `.agents/` read-only in its sandbox: run scaffold.sh and
sync-agents.sh, and write files there, with an approval request to run outside it.
Codex also skips `.codex/hooks.json` until the human trusts it: tell them to trust the
project, then review the harness hook in `/hooks`. Until they do, the write guard is off.

## Invocation
`/harness:init [project type + tech stack]` — the argument is free text from the
human, e.g. `/harness:init web app, pnpm monorepo + Fastify + tRPC + React 19` or
`/harness:init CLI tool in Go`. It answers interview Q0 directly: derive commands,
B2 shape, gate greps, and SOPs from it (confirm the derivations in the interview
summary).

Q0 resolution order (first source that answers wins):
1. **The argument** — free text from the human, as above.
2. **The repo** — on an existing (non-empty) repo, SCAN for the stack: manifests
   (package.json/go.mod/Cargo.toml/pyproject…), workspace layout, lockfiles,
   docker-compose, CI configs, scripts. State the detected type + stack in one line
   and confirm; don't interview for what the code already answers. If the scan is
   ambiguous (mixed signals, monorepo of several stacks), ask — listing what was found.
3. **Recommend** — empty repo and no/partial argument: ask what the project is for
   (if not stated), then propose 2–3 fitting stacks via AskUserQuestion with a
   recommended default and one-line tradeoffs. The human picks.
The human always confirms the stack before anything frozen is generated — detect or
recommend, never silently decide.

`/harness:init upgrade` — project already harnessed (`harness/workflow/workflow.yaml`
exists): skip the procedure below; read `${CLAUDE_PLUGIN_ROOT}/references/upgrade.md`
and follow it.

Philosophy (non-negotiable): the HUMAN owns the harness, the AI writes production
code. The harness is the durable asset; it lives in git, not chat memory. A task is
done when `harness/validate.sh` exits 0 — never on a verbal claim. So: generate the
scaffold, but every frozen decision (SPEC scope, domain rules) comes from the USER —
interview, don't invent.

## Assets shipped with this plugin
All paths below are relative to the plugin root, `${CLAUDE_PLUGIN_ROOT}` — not to this
file's directory and not to the user's project.
- `assets/workflow.yaml` — the three-track relay (solo / fast / full, parallel review+qa,
  one-boot budget), generic, use VERBATIM.
- `assets/roles/*.md` — 7 role contracts (pm, requirements-analyst, solution-architect,
  ux-designer, developer, code-reviewer, qa-tester), generic, use VERBATIM.
- `assets/validate-workflow.sh` — workflow↔contracts sync gate, generic, use VERBATIM (chmod +x).
- `assets/sync-agents.sh` — renders each tool's role agents from workflow.yaml (model
  from the tier; judge roles get the write guard hook); `--check` runs inside the
  workflow gate. `assets/guard-artifact-write.sh` — that pre-tool hook: judge roles
  may write only under `docs/tasks/`. Both VERBATIM.
- `assets/check-mockup.sh` — the mockup gate (self-contained, persona exists, every
  screen reachable; once the spec exists, every `AC-n` tagged `[screen: <id>]` or
  `[non-visual]` and every screen covered); run by the ux-designer and the
  analyst/architect, and over `docs/mockups/*.html` + `docs/tasks/*/mockup.html` inside
  the workflow gate.
  `assets/split-mockup.sh` — generates the per-persona mockups (`<base>-<slug>.html`)
  from one combined source whose screens carry `data-personas`; `--check` runs inside
  the workflow gate, so a stale or hand-edited persona file fails it.
  `assets/mockup-starter.html` — the runtime + conventions every mockup is copied from,
  including the review layer (bottom bar, screen header, screens panel, shortcuts card).
  All three VERBATIM; shipped to every project (the stage simply never triggers without
  `docs/personas/`).
- `assets/templates/` — RULES, SPEC, CLAUDE.md index, validate.sh skeleton, CI workflow
  (ci.yml.template → .github/workflows/harness-gate.yml), `docs/` (dev-map, task-board,
  task, context, resume, persona): instantiate by filling `{{PLACEHOLDERS}}`.
  `assets/templates/settings.json.template` → the project's `.claude/settings.json`:
  allow rules for every harness script plus read-only git (step 3a item 9).
  `assets/templates/codex.rules.template` → `.codex/rules/harness.rules`, the same for Codex.
- `scripts/version.sh` — computes the `.harness-version` stamp (release tag, or commit
  SHA in a dev clone) and materializes a stamp's assets as upgrade's merge base.
- `scripts/scaffold.sh <target> <project-name> <tools>` — copies every verbatim asset plus the
  fixed doc templates, chmods, stamps `.harness-version`, runs the workflow-sync gate.
  Never clobbers. NEVER Read+Write a verbatim asset by hand — run this.

## Procedure

### 1. Survey the project
Detect stack, package layout, existing test/lint/typecheck commands, existing CLAUDE.md
(merge, don't clobber). On an existing repo this survey IS the Q0 stack answer
(pending one-line confirmation). For Q1–Q3 the survey only informs — never replaces —
the interview.

### 2. Interview the user (AskUserQuestion, don't guess)
Keep it to ~2 rounds — each round trip is the human's wall-clock:
- **Round 1:** Q0 alone (everything else derives from it) — skip if the argument
  answered it; a repo scan just needs its one-line confirm, which can ride along in round 2.
- **Round 2:** Q1, Q2, Q4 and Q5 together in ONE AskUserQuestion call (it takes up to 4
  questions); omit Q4 when the stack makes the commands obvious, Q5 when there's no
  GUI client.
- **GUI client → step 2b before sign-off** (personas → v1 mockup → approval).
- **Sign-off:** ONE summary message — drafted Q3 acceptance criteria + derived
  commands/B2 shape + rules — approved or corrected in one reply.

Required answers before writing anything frozen:
0. **What & with what** — what KIND of project is this (web app, CLI, API service,
   library, mobile, …) and what tech stack? Resolve per the Invocation order:
   argument → repo scan (existing repo: detect, state in one line, confirm — don't
   re-ask what the code answers) → recommend 2–3 options with a default. Everything
   downstream — commands, B2 shape, gate greps, skills SOPs — derives from this
   answer. (feeds SPEC §1/§3, harness/skills, validate.sh)
1. **Scope** — what is v1? What is explicitly OUT? (feeds SPEC §2)
2. **Correctness core** — what data must never be corrupted? Who is the authority on
   what (server vs client)? What logic must exist exactly once, frozen where?
   (feeds SPEC §4 + the 2–4 domain RULES)
3. **Acceptance** — 10–15 binary criteria for v1 (draft them, get sign-off; feeds SPEC §8).
   GUI client: drafted only after the v1 mockup is approved (2b), each tagged with
   its screens.
4. **Commands** — typecheck/lint/test/build/run if not detectable from the repo or
   derivable from the Q0 stack answer (then just confirm them in the summary).
   Plus the **affected-tests command** — the stack's own graph tool run against a base
   commit: changed + everything depending on it, transitively (`nx affected -t test
   --base=…`, `turbo run test --filter="...[…]"`, `pnpm --filter "...[…]" test`,
   `vitest run --changed …`, `jest --changedSince=…`, `bun test --changed=…`; Go's test
   cache does it already; no graph tool → the full suite, never a faked selection) —
   and the **shared inputs** that must run everything because no import graph sees
   them (test config/setup, test-DB scripts, schema/migrations, fixtures, code reached
   over HTTP / DB tables / string keys, root files a package reads from outside its
   own dir). Verify the runner's edges by editing one file and checking what runs:
   `vitest --changed` follows imports across workspace packages, `bun test --changed`
   doesn't (a dependent bun package needs its whole suite).
   Adapt B2 to the project type from Q0: server → boot + liveness probe; CLI → run the
   binary with a smoke arg and assert exit 0 + expected output; library → build + import
   smoke test. B2 always proves "it runs", whatever running means for this artifact.
5. **Personas** — ONLY when the project has a web / GUI client (same condition as the
   landing/404 rule): who uses it? Propose 2–4 personas from the Q0/Q1 answers with a
   one-line context each and let the human pick/correct — e.g. for a work-order app:
   *field technician* (phone, one hand, gloves, patchy signal, sunlight),
   *dispatcher* (desktop, many jobs at once, assigns/reschedules),
   *site contact* (opens an emailed link, approves completed work, rarely visits).
   Step 2b then writes each persona's device, context-of-use, top tasks and
   must-never-happen lines for correction. (feeds `docs/personas/<slug>.md`, the
   context.md Personas section, the v1 mockup, and every UI task's `mockup` stage)

### 2b. GUI client only — mockup before anything real
The human shapes the app in static HTML first; nothing that is expensive to change
(stack scaffolder, dependency installs, walking skeleton, frozen SPEC/RULES) exists
until they approve it. A Rust/Tauri/React skeleton built before anyone saw a screen is
the failure this step prevents.
1. `bash "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.sh" <repo> "<project name>" <tools>` now — it
   only copies harness machinery (workflow, roles, check-mockup.sh, mockup starter),
   no stack. Tell the human to restart the tool before the first task (step 4).
   Write `.claude/settings.json` now too (step 3a item 9, harness rules only), so the
   mockup scripts below don't prompt; 3a adds the stack's commands.
2. **Personas (step 0):** write `docs/personas/<slug>.md` per Q5 persona from
   `templates/docs/persona.md` (kebab-case slug — mockups and tasks cite it); one
   message lists each persona's device, context of use, top tasks and must-never-happen
   lines for correction.
3. **v1 mockup:** follow `roles/ux-designer.md` yourself (no sub-agents yet) and build
   `docs/mockups/index.html` from `harness/workflow/mockup-starter.html`, AS the personas,
   (hand-edited static HTML with no build step: do not scaffold a generator)
   covering the Q1 v1 scope — every screen, flow, and non-happy state the v1 has.
   Several personas: tag each screen `data-personas="<slug> …"` and run
   `bash harness/split-mockup.sh`. It writes `index-<slug>.html` per persona, linked for
   the review bar's persona switch (`P` / `Shift+P`; see ux-designer.md). Edit only
   `index.html` and re-run the split. `bash harness/check-mockup.sh` must exit 0 (no SPEC
   yet, so it checks structure and flow only).
4. **Iterate:** give the human the path (`open docs/mockups/index.html`) and a one-line-
   per-screen list; ask approve, or what to change. Revise and re-check until they say
   approved — explicitly, never on silence. Stay in static HTML the whole time: if the
   human asks for real code, say the mockup is approved first.
5. Then the sign-off above: the Q3 acceptance criteria are drafted FROM the approved
   mockup, each tagged `[screen: <id>, …]` or `[non-visual]`, every screen covered.
   SPEC §8 records the approval verbatim with its date.

### 3. Generate — maximize parallelism, minimize gate boots
Only `validate.sh` depends on anything (it needs the skeleton/commands to exist);
every other file is independent once the sign-off is in. So:

**3a. First message after sign-off — all of these as parallel tool calls:**
- `bash "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.sh" <repo> "<project name>" <tools>` (GUI client:
  already ran in 2b — skip) — workflow.yaml,
  roles/, validate-workflow.sh (repo root = its parent's parent), task-board,
  resume.md, docs/tasks/, sync-agents.sh + guard (and runs it: the role agents),
  the `.harness-version` stamp (skipped and reported when no valid stamp exists, e.g.
  a dev clone with dirty `assets/` — upgrade then falls back to a 2-way diff). Report its skips; an existing file it skipped needs a manual merge.
- **Empty repo → start the walking skeleton now, in the background**
  (`run_in_background`): the stack's OFFICIAL scaffolder where one exists
  (`pnpm create vite`, `go mod init`, `cargo new`, `uv init`, …) + dependency install,
  instead of hand-writing manifests/configs. Installs are the slow part; let them
  overlap the writes below.
- Write calls for every judgment file:
  1. `SPEC.md` from template — mark **FROZEN v1** with today's date (sign-off is in).
  2. `RULES.md` from template — R1 (Definition of Done) + R2 (SPEC is law) + the
     interviewed domain rules + the STANDING CROSS-CUTTING rules that fit this stack
     (soft-delete-by-default when the project persists user data; standard landing +
     not-found pages when it has a web/GUI client — both shipped in the template,
     include only those that apply) + no-placeholder/config/logging/baseline/
     artifact-ownership. Renumber contiguously; keep it ~10 rules, lean red lines, not
     a style guide. Each standing rule that's mechanically checkable gets a matching
     Category-C grep (the template carries adaptable examples for soft-delete and
     landing/404).
  3. `harness/skills/{run,build,test,validate}.md` — short SOPs with the real commands
     (validate documents all three gate modes). `resume.md` came from scaffold.sh.
  4. `harness/context.md` from `templates/docs/context.md` — a ~30-line digest
     (commands, frozen-rule one-liners, file map) that every sub-agent reads FIRST;
     full SPEC/RULES only where the task touches them. Regenerate it whenever
     commands/rules/layout change.
  5. `docs/dev-map.md` from `templates/docs/dev-map.md`.
  5b. Personas were written in 2b (GUI client). No GUI → no `docs/personas/`, no
     `docs/mockups/`, and delete context.md's Personas section.
  6. `scripts/init.sh` — CONDITIONAL: only when the Q0 stack has prerequisites to
     materialize (service containers, .env, migrations, codegen). One idempotent
     script: services up → `.env` from `.env.example` if absent → deps install →
     wait-until-ready → migrate. chmod +x. Skip entirely when setup is just an
     install (library, static frontend) — a wrapper around one command is noise.
     When generated: resume.md step 0 runs it, and CI's env/services blocks reuse it
     where CI-compatible — setup-as-code, written once, not re-derived per session.
  7. `.github/workflows/harness-gate.yml` from ci.yml.template — CI defines NO checks
     of its own; it sets up the toolchain/services/env from the Q0 stack, then runs the
     same `bash harness/validate.sh`. Gate fails on missing prerequisites, so CI must
     provide them (service containers, generated .env). Skip this file only if the
     repo has no GitHub remote AND the user declines; otherwise generate it.
  8. The index file (`CLAUDE.md` / `AGENTS.md`, see the tool table) from
     `templates/CLAUDE.template.md` (merge with any existing content — read it first).
  9. `.claude/settings.json` from `templates/settings.json.template` — pre-approves the
     harness's own commands so every gate run doesn't stop for a permission prompt.
     Append one `Bash(<cmd>:*)` rule per Q4 command (typecheck/lint/test/build/run,
     exactly as context.md writes them) and `Bash(bash scripts/init.sh:*)` when item 6
     generated it. Allow rules only — never deny/ask rules, `defaultMode`, or broad
     patterns like `Bash(npm:*)`. File exists → merge into its `permissions.allow`,
     keep everything else. Claude Code asks the human before writing a settings file:
     that prompt is their consent, so name the rules in the sign-off summary.
     Limits to tell the human: project rules apply only once the folder is trusted,
     and an org's managed setting `allowManagedPermissionRulesOnly` ignores them
     (then their admins must add the rules to managed settings).
     **Codex:** write `.codex/rules/harness.rules` from `templates/codex.rules.template`
     instead, one `prefix_rule` per command, each command word its own string. An allow
     rule also takes the command out of the sandbox: say so in the sign-off summary.
     **Antigravity:** no project file is documented. List the commands and tell the human to
     allow them at Project scope in `/permissions`.

**3b. Skeleton + gate (sequential — needs 3a done).**
- **Empty repo → walking skeleton.** The gate never skips, so an empty repo gets the
  MINIMUM code that makes every category judge something real: on top of the
  scaffolder output, a runnable entry (server: liveness route; CLI: smoke arg;
  library: importable module), at least one real test — ideally guarding part of the
  correctness core from interview Q2 (e.g. the frozen state machine + its tests) —
  and config files the C greps check. Nothing more: features stay tasks (T-001+),
  the skeleton just proves the gate's verdict is earned, not vacuous.
- `harness/validate.sh` from skeleton — wire Categories A (build/static), B (tests:
  the full and the affected command from Q4, and the project's shared inputs into
  `GLOBAL_INPUTS`),
  B2 (boot the runnable artifact + liveness probe; fail-not-skip; kill+wait cleanup),
  C (one grep per mechanically-checkable rule), D (calls validate-workflow.sh).
  chmod +x. The template FAILS until it is really filled: each category ends in
  `wired <cat>` (zero checks there = FAIL), and section 0 fails on any `{{…}}` left in
  SPEC/RULES/CLAUDE/AGENTS/harness/docs/CI — delete unused example lines, don't leave them.
- Iterate with `bash harness/validate.sh --no-boot` until green (fix what each failure names,
  re-run — don't re-run the whole gate to check a one-line fix that a single command
  proves). Then run the FULL gate ONCE: **it must pass on the clean scaffold before
  you claim done.** A B2 failure there → fix, re-run full.

**3c.** Suggest a git commit ("harness: Level-3 scaffold") — the user decides.

### 4. Teach the loop (tell the user, briefly)
- **Restart the tool before the first task.** Claude Code reads `.claude/agents/`
  only at session start (do the same on Codex and Antigravity), so the role sub-agents this scaffold just wrote don't exist
  in this session yet; spawning one fails with `Agent type '<role>' not found`.
  `claude --continue` restarts and keeps the conversation.
- Every session starts with `harness/skills/resume.md`: git state → task-board →
  baseline `--no-boot` gate. The board and git are the truth, not chat memory.
- New feature = new task `T-00X`: PM (the main session) writes `docs/tasks/T-00X/task.md`,
  picks the SIMPLEST track that fits (mechanical rules in pm.md — solo for trivial
  mechanical changes, fast is the DEFAULT, full only on an explicit trigger;
  promote-never-demote), then routes one ISOLATED sub-agent per stage by role name
  (`subagent_type: code-reviewer` …) with NO `model` param — the role's agent file
  carries the tier's model and the judges' write guard (`tier_models` change →
  re-run `bash harness/sync-agents.sh`; the gate fails until you do); each reads
  `harness/context.md` first plus its contract's inputs and writes its artifact.
  Downstream NEVER edits upstream — blockers roll back via the PM.
- GUI projects, every task that adds or changes a screen or flow: **persona first**
  (the PM names the persona(s) in task.md — step 0), **then the mockup** (`ux-designer`
  builds a clickable static-HTML mockup AS the persona; the PM opens it for the human;
  feedback re-runs the designer), **then spec/design** — only after the human's
  explicit approval, with every criterion tagged with the screens that show it. QA
  later walks the real app through the task's touched screens as the persona. A small edit to an
  already-approved mockup (button, field, copy, a state on an existing screen) is a
  **patch**, not a task: the main session edits a copy (`docs/tasks/<id>/mockup.html`),
  marks the change `data-changed`, bumps `<meta name="mockup-version">` (v1 → v1.1),
  opens it for the human to SEE (`open …#<screen>`), and on approval promotes the copy
  over `docs/mockups/index.html` and logs `CHANGELOG.md` (`roles/ux-designer.md`,
  "Patching"). A new screen or flow is never a patch.
- After dev, spawn reviewer and QA IN PARALLEL (one message, two sub-agents; with
  `agent_tools: []`, play review then QA yourself). Done
  requires both verdicts; either failure rolls back to dev and both re-run.
- Every gate run on a task passes `--base <task.md Base>`: tests run only on the
  AFFECTED set (changed + dependents), falling back to the whole suite on no base, a
  non-ancestor base, or a shared-input change. CI passes no base → always everything.
- ONE boot per task: dev runs `bash harness/validate.sh --no-boot`, reviewer `--static`, QA the
  FULL gate (the only boot). Solo track: the main session runs the full gate — there
  the gate is the verdict. No self-grading on fast/full.
- The suite runs once per task too: a passing `--no-boot` stamps the tree, and QA's full
  gate reuses it while the code is unchanged (`--fresh` forces a re-run; CI always runs
  all). QA tests the CHANGE — criteria, the screens they tag, the diff's direct consumers
  (task.md's **Base** line) — not the whole system.
- Discipline that keeps loops recoverable: ONE task active at a time; the board is
  append-only (update status, never delete/reorder); out-of-scope bugs get logged to
  the board's Bugs section the moment they're found (fix or defer as a task, never
  silently either); dev-notes record the WHY — the next session won't share this
  context window.
- The PM stamps start/end per stage in the routing log — tune the workflow from
  measurements, not vibes.
- The gate will block real work. That is the point. Fix the work, not the gate.

## Hard-won portability notes (bake into generated files where relevant)
- One invocation form per command: `bash harness/<script>.sh [args]` from the repo
  root, one command per Bash call. No `./`, no `cd … &&`, no `&&`/`;` chains, no pipes
  (`2>&1 | tail`). Claude Code matches every part of a chained command against the
  allow rules separately, so one prefix rule per script only holds if the text never
  varies. Generated SOPs, context.md and dev-map write commands in exactly this form.
- bash gates: `set -uo pipefail` WITHOUT `-e` (cleanup must run; track a fail flag).
- macOS/BSD grep/sed: `[[:space:]]`, never `\s`.
- zsh: `$H:assets/...` parses `:a` as a path modifier — write `"${H}:assets/..."`.
- scan() greps must exclude node_modules/dist/build/.vite.
- Gate checks FAIL when prerequisites are missing (DB down, .env absent) — never skip.
- B2 exists because "compiles" ≠ "runs": boot the actual artifact, probe, clean up children.
- Gate speed is iteration count: order checks cheapest-first; an A failure skips B/B2
  (noise on a broken build) but still runs the cheap C/D. Dev iterates on TARGETED
  tests (touched unit only) and runs the full `--no-boot` gate once at stage end.
