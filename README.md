<img align="right" src="assets/logo.svg" width="80" alt="End user, product manager, designer, software engineer, QA, security and operations sharing one validation gate">

# harness-init

**A task is done when `bash harness/validate.sh` exits 0.**

You own the harness, the AI writes the code. The `harness` plugin for Claude Code, Codex
and Antigravity turns your approved scope and rules into a project workflow with one
validation script. Git keeps the decisions and task history. Your team and CI run the same checks.

Role agents (analyst, architect, UX designer, developer, reviewer and QA) hand each task
along. The reviewer and QA judge the developer's work but never fix it themselves.

## Install

Pick your tool, then restart it. Gemini CLI itself is unsupported.

**Claude Code** (2.1.275 or later) · Run in a session

```text
/plugin install harness --marketplace cs4dev/harness-init
```

<details>
<summary>Install Claude Code’s plugin from the shell or share it with the project</summary>

```sh
claude plugin marketplace add cs4dev/harness-init
claude plugin install harness@cs4dev
```

Add `--scope project` to the second command to share the plugin through the repo.

</details>

**Codex** · Run in a shell

```sh
codex plugin marketplace add cs4dev/harness-init
codex plugin add harness@cs4dev
```

**Antigravity** · Run in a shell

```sh
agy plugin install https://github.com/cs4dev/harness-init
```

## Quick start

Open the project root and run the skill once. After setup, **restart before the first
task** to load the role agents. Skip this restart if you chose no sub-agents.

| Tool | Start setup | Restart and keep the chat |
|---|---|---|
| Claude Code | `/harness:init` | `claude --continue` |
| Codex | `$harness:init` | `codex resume` |
| Antigravity | Ask “Use the harness init skill to set up this project” | `agy --continue` |

1. **Confirm the stack.** Describe it up front (e.g. `/harness:init CLI tool in Go`), confirm
   what init detects, or choose from 2–3 suggestions for an empty repo.
2. **Set the scope.** Define what belongs in v1, what data must stay intact and which
   logic must live in one place. For a GUI, approve a clickable mockup first.
3. **Sign off.** Review the proposed rules, commands and 10–15 pass/fail criteria.
   Only then does init freeze the spec, finish the scaffold and run the gate.

**Codex users** — Allow rules run matching commands **outside the sandbox**.
Codex ignores the write guard until you trust the project and review the hook in `/hooks`.

## What you get

| In your repo | Purpose |
|---|---|
| `SPEC.md` and `RULES.md` | Frozen v1 scope, acceptance criteria and roughly ten project rules |
| `harness/validate.sh` | One gate for local work and GitHub Actions |
| `harness/context.md` and `harness/skills/` | A short project guide and steps to resume, run, build, test and validate |
| `harness/workflow/` | Three tracks, seven role contracts and a mockup starter |
| `docs/task-board.md` and `docs/tasks/` | Append-only task history, decisions and verdicts |
| `docs/personas/` and `docs/mockups/index.html` | GUI users and the approved v1 mockup |

In an empty repo, init adds a minimal runnable project and a real test so the gate has
something to check. Missing prerequisites such as a required database or `.env` fail the gate.

## How a task flows

Start each session with `harness/skills/resume.md`. It checks Git, reads the board and
runs the baseline gate with `--no-boot`. The main session acts as PM, keeps one task
active and records its base commit and track in `docs/tasks/T-00X/task.md`.

```mermaid
flowchart LR
  T[Task] -->|screen or flow change| M[Mockup] -->|you approve| S[Spec or design]
  T -->|no UI change| S
  S --> D[Development]
  D --> R[Review] -->|approve| G{Both pass?}
  D --> Q[QA + full gate] -->|pass| G
  G -->|yes| X[Done]
  R -->|reject| D
  Q -->|fail| D
```

This is the `fast` and `full` flow. `solo` goes straight from the edit to the full gate.

| Track | When to use it | Steps |
|---|---|---|
| `solo` | Mechanical edit with no new behavior, such as a typo | Main session edits → full gate |
| **`fast`** (default) | Bug fix or bounded feature | Spec → development → review + QA |
| `full` | New endpoint, schema change, migration, frozen scope or rules change, cross-package contract change, new external dependency or service | Design → development → review + QA |

For screen or flow changes on `fast` and `full`, **approve the mockup before spec,
design or code**. Review and QA run in parallel with sub-agents. Both must pass.
If either fails, development resumes and both checks run again.

The PM can promote a task, never demote it. Blockers go back to the owning stage.
Log unrelated bugs on the board immediately, then schedule or defer them.

## Reference

<details>
<summary><b>Gate checks, test selection and reuse</b></summary>

| Category | Check |
|---|---|
| A | Build, typecheck and lint |
| B | Tests |
| B2 | Run the real artifact and probe a server route, smoke-test a CLI or import a library |
| C | One grep per mechanically checkable rule |
| D | Check workflow files, role contracts and generated agents for drift |

Pass `--base <commit>` from the task to each gate run. Development uses `--no-boot`
(A, B, C, D), review uses `--static` (A, C, D), and QA runs the full gate including B2.
On `solo`, the main session runs the full gate. If A fails, the gate skips B and B2
but still checks C and D.

B uses the stack’s dependency graph to test changes and all transitive dependents.
It runs the whole suite if selection is unreliable, the base is missing or outside
HEAD’s ancestry, or shared inputs such as lockfiles, setup or migrations change.
CI supplies no base and runs everything.

A passing test run stores a tree hash in `.git/`. QA can reuse it while code is unchanged
(task notes don’t count). Use `--fresh` to force a rerun. QA also checks each acceptance
criterion, its screens and direct consumers of the changed code.

</details>

<details>
<summary><b>Tool files, multiple tools and running without sub-agents</b></summary>

| File or setting | Claude Code | Codex | Antigravity |
|---|---|---|---|
| Project index | `CLAUDE.md` | `AGENTS.md` | `AGENTS.md` |
| Role agents | `.claude/agents/` | `.codex/agents/` | `.agents/agents/` |
| Write guard | In each guarded agent file | `.codex/hooks.json` | `.agents/harness-guard/` |
| Allowed commands | `.claude/settings.json` | `.codex/rules/harness.rules` | Project scope in `/permissions` |

Tell init which tools your team uses. When both indexes exist, `CLAUDE.md` imports
`@AGENTS.md`. To change agents later, edit `harness/workflow/workflow.yaml` and run
`bash harness/sync-agents.sh`. The gate rejects stale agents.

- Set `agent_tools: [claude, codex, antigravity]` with the tools you use. Adjust
  `tier_models`, `tier_models_codex` or `tier_models_antigravity` for your plan.
- Set `agent_tools: []` to remove generated agents on sync. The main session performs
  each role in sequence, including review then QA. Stages, artifacts, approvals and
  the gate stay the same. You lose independent review, per-role models and the write
  guard. A fresh session before review can help.

The guard restricts planning, UX, review and QA file writes to `docs/tasks/`.

</details>

<details>
<summary><b>Permission prompts and sandbox access</b></summary>

Review the proposed commands at sign-off. They cover individual harness scripts,
stack commands and any generated setup script. Claude Code also gets read-only Git
commands (`status`, `log`, `diff`).

- **Claude Code** asks before writing settings. Run one command at a time from the
  repo root, e.g. `bash harness/validate.sh`. Rules match command prefixes such as
  `Bash(bash harness/validate.sh:*)`. Chains and pipes need separate matches for each
  part. Trust the folder first. If `allowManagedPermissionRulesOnly` is set, admins
  must add the rules to managed settings.
- **Codex** allow rules run commands outside the sandbox. Setup and agent sync may
  need approval to write under `.codex/` or `.agents/`.
- **Antigravity** has no documented project file for allowed commands. Add the
  commands init lists at Project scope in `/permissions`.

</details>

<details>
<summary><b>Mockup approval, keyboard controls and multiple personas</b></summary>

At init, describe each persona’s device, working conditions and tasks. Iterate on
`docs/mockups/index.html` before acceptance criteria, frozen scope or stack installation.

For UI tasks, the PM names personas in `task.md`. The UX designer builds a clickable,
self-contained `docs/tasks/T-00X/mockup.html` at the intended viewport with real copy,
error, empty and offline states. Small patches to existing screens with no new flow
can skip the formal mockup stage. The main session edits a copy and still needs your
visual approval before replacing the original.

`check-mockup.sh` rejects external resources and unreachable screens. Each subsequent
criterion needs a tag like `[screen: signoff]` or `[non-visual]`. Every screen needs
coverage. QA walks the affected screens in the real app as the persona.

| Review bar key | Action |
|---|---|
| `0` | List screens |
| `←` / `→` | Previous / next screen |
| `i` | Show screen info |
| `.` | Toggle the bar |
| `P` / `Shift+P` | Switch personas |

Click an unwired area to highlight interactive elements. Headless screenshots hide
the bar unless the URL includes `?bar`.

For several personas, tag screens with `data-personas="parent kid"` and run
`bash harness/split-mockup.sh`. Each generated file (e.g. `index-parent.html`) opens
at that persona’s first screen and viewport. Edit only the combined source and rerun
the split. Stale persona files fail the gate.

</details>

## Upgrade an existing project

Updating the plugin leaves existing scaffolds unchanged. Start with a clean Git tree,
update your plugin, then run the upgrade skill in the project.

| Tool | Shell commands | In the project |
|---|---|---|
| Claude Code | `claude plugin marketplace update cs4dev`<br>`claude plugin update harness@cs4dev` | Restart or `/reload-plugins`, then `/harness:init upgrade` |
| Codex | `codex plugin marketplace upgrade cs4dev` | `$harness:init upgrade` |
| Antigravity | `agy plugin install https://github.com/cs4dev/harness-init` | Ask “Use harness init to upgrade the harness” |

Upgrade merges workflow, role, helper script and mockup starter updates, regenerates
agents and runs the gate. Review the resulting diff before committing. Project-owned
files including `SPEC.md`, `RULES.md` and `harness/validate.sh` stay untouched.

<details>
<summary>Local edits, merge conflicts and automatic plugin updates</summary>

Upgrade uses the release tag or development commit in `harness/workflow/.harness-version`
as the base for `git merge-file`, looking locally then on GitHub. It preserves local
edits and asks about conflicts. Without a usable base, review a two-way diff together.
See the [upgrade procedure](references/upgrade.md).

Claude Code’s third-party marketplace auto-update is off by default. Enable it in
`/plugin` → Marketplaces → cs4dev → Enable auto-update.

</details>

## Contributing

Load a clone with `claude --plugin-dir .` or `/plugin marketplace add ./`.
Read the [init procedure](skills/init/SKILL.md) and [workflow](assets/workflow.yaml).
Run `bash harness/validate.sh` with Python 3 and the Claude CLI installed.
CI runs the same gate on Linux and macOS.

<details>
<summary>Validation and release rules</summary>

The gate checks throwaway scaffolds, rejection of broken workflows and unfinished
gate templates, plugin manifests (`claude plugin validate`) and version stamps.

Changes under `skills/`, `assets/`, `scripts/` or `references/` since the current
release tag require a version bump. Keep `.claude-plugin/plugin.json` and the root
`plugin.json` in sync so plugin users receive updates. On merge to main, CI tags
`v<version>` for future scaffolds and upgrades.

</details>

## License

[MIT](LICENSE)
