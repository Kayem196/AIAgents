# Codex multi-agent / subagent spec, for porting the devpipe orchestrator

Researched 2026-10-12. Sources are primary only: the OpenAI docs and the `openai/codex` repo on the `main` branch. The latest stable release at research time was `rust-v0.162.1` (2026-10-09). Blogs were used only to locate primary sources.

> **The docs moved.** `developers.openai.com/codex/*` now returns a 308 redirect to `learn.chatgpt.com/docs/*`. For example, `/codex/subagents` goes to https://learn.chatgpt.com/docs/agent-configuration/subagents. You can append `.md` to any docs URL to get raw markdown. Index: https://learn.chatgpt.com/llms.txt

Key URLs:
- Subagents doc: https://learn.chatgpt.com/docs/agent-configuration/subagents.md (called "SUB" below)
- Config reference: https://learn.chatgpt.com/docs/config-file/config-reference.md (called "CFG" below)
- Models: https://learn.chatgpt.com/docs/models.md and https://learn.chatgpt.com/docs/model-selection.md
- Skills: https://learn.chatgpt.com/docs/build-skills.md
- Sandbox: https://learn.chatgpt.com/docs/sandboxing.md and https://learn.chatgpt.com/docs/agent-approvals-security.md
- Permission profiles (beta): https://learn.chatgpt.com/docs/permissions.md
- Tool schemas (source): https://github.com/openai/codex/blob/main/codex-rs/core/src/tools/handlers/multi_agents_spec.rs
- request_user_input schema: https://github.com/openai/codex/blob/main/codex-rs/core/src/tools/handlers/request_user_input_spec.rs
- Agent file parser: https://github.com/openai/codex/blob/main/codex-rs/agent-roles/src/agent_role_config.rs, plus `loader.rs` and `discovery.rs` in the same folder
- Config structs: https://github.com/openai/codex/blob/main/codex-rs/config/src/config_toml.rs (`AgentsToml`, `AgentRoleToml`, `ToolsToml`)
- Defaults: https://github.com/openai/codex/blob/main/codex-rs/core/src/config/mod.rs
- Feature flags: https://github.com/openai/codex/blob/main/codex-rs/features/src/lib.rs
- Spawn config and inheritance: https://github.com/openai/codex/blob/main/codex-rs/core/src/agent/child_config.rs and `agent/role.rs`

---

## 1. Custom agent file format

**Locations** (SUB): `~/.codex/agents/*.toml` for personal agents and `.codex/agents/*.toml` for project agents.
- Discovery walks the folder **recursively** and loads every `*.toml` file (`discovery.rs`).
- Each file defines one agent.
- The `name` field is the source of truth. The filename is only a convention.
- If a custom name matches a built-in agent (`default`, `worker`, `explorer`), the custom agent wins.

**Required keys** (SUB table and `agent_role_config.rs` validation):

| Key | Type | Notes |
|---|---|---|
| `name` | string | Must be non-empty. This is the value passed as `agent_type` when spawning. |
| `description` | string | Must not be blank. It is shown to the parent model in the `spawn_agent` tool description as role guidance. |
| `developer_instructions` | string | Must not be blank. This is the agent's system or role prompt. |

**Optional agent-file-only key**
- `nickname_candidates`: an array of strings, with at least one entry. These are display nicknames for spawned instances.

**Optional config keys.** Any other key that `config.toml` accepts also works, because the file is loaded as a config layer for the spawned session. SUB names these:
- `model`
- `model_reasoning_effort`
- `sandbox_mode`
- `mcp_servers.<id>`, including `enabled_tools` and `disabled_tools`
- `[[skills.config]]` (`path`, `enabled`)

Other keys that are valid by inference (any `config.toml` key; listed in CFG but not tested in an agent file):
- `web_search`: `"disabled" | "cached" | "indexed" | "live"`
- `approval_policy`
- `model_reasoning_summary`
- `features.*`
- `tools.view_image`
- `default_permissions` and `[permissions.*]` (beta)

**Not supported:** there is **no per-agent tool allowlist key** for built-in tools, comparable to Claude's `tools:`. See section 4.

**Model and effort precedence** (SUB):
1. The agent file's `model` and `model_reasoning_effort` take precedence.
2. Before the file is applied, each setting resolves in this order: explicit spawn value, then the `[agents]` default, then the parent's value.
3. If a file sets only `model`, the previously resolved effort is kept. Set both.

When a role file pins `model` (and effort), the spawn tool tells the parent model: "This role's model is set to `X` and its reasoning effort is set to `Y`. These settings cannot be changed." (`agent/role.rs`).

**Inheritance:** `sandbox_mode`, `mcp_servers` and `skills.config` inherit from the parent when the file omits them (SUB).

**Alternative declaration in `config.toml`** (CFG and `AgentRoleToml`). Use this when directory discovery is unreliable; see section 5.

```toml
[agents.architect]
description = "..."                          # required unless the role file supplies it
config_file = "./agents/architect.toml"      # resolved relative to this config.toml
nickname_candidates = ["Vitruvius"]
```

**Example:** `.codex/agents/code-reviewer.toml`. The format matches the SUB examples.

```toml
name = "code_reviewer"
description = "Build loop step C. Read-only reviewer that checks ONE task's changes for correctness, security, test strength and scope, runs the checks itself, then approves or requests changes."
nickname_candidates = ["Reviewer"]
model = "gpt-6.1-sol"
model_reasoning_effort = "high"
sandbox_mode = "read-only"
web_search = "disabled"
developer_instructions = """
You are the devpipe code reviewer. Do not edit source files.
Verify claims by running the project's test command yourself.
End with a verdict line: APPROVED or CHANGES_REQUESTED, then findings with file:line references.
"""

[mcp_servers.docs]
url = "https://developers.openai.com/mcp"
enabled_tools = ["search", "fetch"]   # MCP-level allowlist (CFG: mcp_servers.<id>.enabled_tools)
```

**Naming advice:** use snake_case names such as `architect` or `code_reviewer`. Every doc example uses snake_case or kebab-case. I found no validation that rejects `:` in a name, but `devpipe:architect`-style names are **untested**. Avoid them.

---

## 2. Spawning, waiting and follow-ups from the main session

**Spawning is model-driven.** The main agent calls built-in tools. You trigger them through natural language, or through AGENTS.md or skill instructions. There is no `/spawn` command.

The `spawn_agent` description in source contains this rule:

> "Do not spawn sub-agents unless the user or applicable AGENTS.md/skill instructions explicitly ask for sub-agents, delegation, or parallel agent work."

SUB also states that local Codex "delegate[s] when you ask directly or when applicable AGENTS.md or skill instructions request it."

**Two tool backends exist.** Which one a session gets depends on config and the model catalog. See `Config::multi_agent_version_for_model` in `core/src/config/mod.rs`:
- **V1**: chosen when `features.multi_agent = true`, the default ("stable; on by default"). CFG says the flag enables "`spawn_agent`, `send_input`, `resume_agent`, `wait_agent`, and `close_agent`".
- **V2**: chosen when `features.multi_agent_v2 = true` (default false), **or when the selected model's catalog entry says V2**.
- Bug reports show the desktop app using V2, under the `collaboration` namespace (issue #32291).
- **Unconfirmed:** which backend a given model or client picks by default. Write the skill so it names the operations and lets Codex map them to the tools it has.

### V1 tools (namespace `multi_agent_v1`)

Source: `multi_agents_spec.rs`.

| Tool | Parameters | Returns |
|---|---|---|
| `spawn_agent` | All optional:<br>- `message` (string task)<br>- `items` (structured input: text, image, local_image, audio, local_audio, skill, mention)<br>- `agent_type` (role name; omit to get `default`)<br>- `fork_context` (bool; true copies the parent history)<br>- `model`<br>- `reasoning_effort` | `{agent_id, nickname}` |
| `send_input` | - `target` (required, agent id)<br>- `message` or `items`<br>- `interrupt` (bool; true redirects now, false queues) | `{submission_id}` |
| `wait_agent` | - `targets` (required, array of ids; returns when the first one finishes)<br>- `timeout_ms` (default 30000, minimum 10000, maximum 3600000) | `{status: {id: {completed: "<final message>"} \| {errored} \| "running"...}, timed_out}` |
| `resume_agent` | `id` (required) | `{status}`. Reopens a closed agent. |
| `close_agent` | `target` (required) | `{previous_status}` |

V1 notes:
- `agent_type` combined with `fork_context: true` is **rejected**, with the error "Full-history forked agents inherit the parent agent type" (`child_config.rs`). For named agents, pass a self-contained `message` and leave `fork_context` unset or false.
- The `close_agent` description says: "Completed agents remain open and count toward the concurrency limit until closed."

### V2 tools (default namespace `collaboration`)

| Tool | Parameters |
|---|---|
| `spawn_agent` | - `task_name` (required, `[a-z0-9_]`)<br>- `message` (required)<br>- `agent_type`, `fork_turns` (`"all"` default, or `"none"`), `model`, `reasoning_effort`: all optional and **may be hidden** by config |
| `followup_task` | `target` and `message`, both required. Triggers a turn if the agent is idle. |
| `send_message` | `target` and `message`. Queues a message and does not trigger a turn. |
| `wait_agent` | `timeout_ms`. Waits for any mailbox update. It returns only a summary; the final answer arrives as a message. |
| `list_agents` | `path_prefix` |
| `interrupt_agent` | `target` |

### Equivalent of Claude's SendMessage (keeping an agent warm)

**Supported.**
- **V1:** call `send_input(target=<agent_id>, message=...)`, then `wait_agent(targets=[<agent_id>])`. The tool description says: "reuse the agent by send_input if you believe your assigned task is highly dependent on the context of a previous task." Do not call `close_agent` while you still want the agent warm. If it was closed, call `resume_agent` first.
- **V2:** call `followup_task(target=<task_name or id>, message=...)`.
- SUB also documents that Codex handles "routing follow-up instructions, waiting for results, and closing agent threads."

### Surfaces

SUB: "Current Codex releases enable subagent workflows by default. Subagent activity appears in the ChatGPT desktop app, Codex CLI, and the IDE extension."
- **CLI:** `/agent` switches between and inspects threads. Approval prompts from inactive threads show the source thread; press `o` to open that thread.
- **IDE:** a background-agent panel appears above the composer.
- **ChatGPT Work (web):** custom agent files do not apply. Agents run hosted.

### `[agents]` config

Sources: CFG and `AgentsToml`.

| Key | Default | Notes |
|---|---|---|
| `agents.enabled` | `true` | `false` disables multi-agent tools. |
| `agents.max_concurrent_threads_per_session` (legacy alias `max_threads`) | V1: **6**. V2: 4 including root, so 3 children. | Source: `DEFAULT_AGENT_MAX_THREADS` and `DEFAULT_MULTI_AGENT_V2_MAX_CONCURRENT_THREADS_PER_SESSION`. The docs only say "Codex chooses the default". Excludes the primary thread. |
| `agents.max_depth` | **1** | `DEFAULT_AGENT_MAX_DEPTH`. Applies to V1 only and is "Ignored by V2". At depth 1, a child cannot spawn its own children. **Not in the current docs**; confirmed only in source. |
| `agents.default_subagent_model` | unset | An explicit spawn model overrides it. |
| `agents.default_subagent_reasoning_effort` | unset | An explicit spawn effort overrides it. |
| `agents.interrupt_message` | `true` | |
| `agents.job_max_runtime_seconds` | — | **Removed**. Kept as a no-op. |
| `agents.<name>.description`, `.config_file`, `.nickname_candidates` | | Role declarations. |

---

## 3. Structured questions to the user (AskUserQuestion equivalent)

**The tool exists: `request_user_input`.** Schema from `request_user_input_spec.rs`:

```json
{ "questions": [ {                       // "Prefer 1 and do not exceed 3"
    "id": "approve_scope",               // snake_case
    "header": "Scope gate",              // 12 characters or fewer
    "question": "Approve the MVP scope?",// single sentence
    "options": [                         // 2-3 mutually exclusive choices; recommended first with "(Recommended)" suffix
      {"label": "Approve (Recommended)", "description": "Proceed to architecture."},
      {"label": "Revise", "description": "Send back to scope-guardian with notes."}
    ] } ] }
```

The client adds a free-form "Other" option automatically, so do not include one.

**Availability limits** (`tool_config.rs`, `config_types.rs`, `request_user_input.rs`):
- It is allowed **only in Plan mode** by default (`ModeKind::allows_request_user_input()` returns `Plan` only).
- In Default mode the tool returns "request_user_input is unavailable in Default mode".
- Default mode can enable it with `features.default_mode_request_user_input = true`. That flag is at stage **UnderDevelopment** and defaults to false, so do not rely on it.
- It is root-thread only: "request_user_input can only be used by the root thread". Subagents can never ask.
- It can be turned off with `[tools.experimental_request_user_input] enabled = false`. It is on by default.
- It is not available in non-interactive `codex exec` runs. This is inferred, because exec has no TUI collaboration mode.

**Recommended pattern for approval gates in Default mode:**
- End the turn with a short numbered menu, for example "Reply 1 = approve, 2 = revise, 3 = stop", and resume on the user's reply.
- If you want, add an instruction such as "if `request_user_input` is available, use it; otherwise ask in chat and stop".
- **Unconfirmed:** whether the desktop app or IDE expose a different structured-question UI in Default mode. Source shows an experimental `request_user_input_async` that is model-catalog gated.

---

## 4. Restricting a subagent

**Sandbox modes** (CFG `sandbox_mode`; descriptions from https://learn.chatgpt.com/docs/sandboxing.md):

| Mode | What it allows |
|---|---|
| `read-only` | "The agent can inspect files, but it can't edit files or run commands without approval." |
| `workspace-write` | Read anywhere, edit inside the workspace, and run routine local commands. Network is off unless `sandbox_workspace_write.network_access = true`. `.git`, `.agents` and `.codex` stay protected as read-only. |
| `danger-full-access` | No sandbox at all. |

**Can a read-only agent run tests or git?** Partly. The approvals page (https://learn.chatgpt.com/docs/agent-approvals-security.md) says that with `--sandbox read-only --ask-for-approval on-request`, "Codex can read files and run commands within the read-only sandbox".
- Commands that only read (`git status`, `git diff`, `git log`, `rg`) work.
- Anything that writes fails or needs approval. That includes test runners writing caches, coverage or `bin/obj` output, package restores, and network calls.
- In non-interactive runs, or under `approval_policy = "never"`, an action that needs approval fails and the error goes back to the parent (SUB).
- So a Pester or pytest run that writes nothing may pass in read-only. A `dotnet test` or `npm test` run that builds will likely fail.
- Recommended split: reviewers and auditors use `workspace-write`, with a "never edit source files" rule in `developer_instructions`. Alternatively, keep them `read-only` and let the **orchestrator** run the tests.

**There is no tool allowlist.** The available levers are:
- `sandbox_mode` and `approval_policy`.
- `web_search = "disabled"`.
- `mcp_servers.<id>.enabled_tools` and `disabled_tools`.
- `features.shell_tool = false`, which removes shell entirely so tests cannot run.
- Beta permission profiles (`default_permissions`, `[permissions.<name>.filesystem]` with per-glob `read`, `write` or `deny`). The permissions doc says these "do not compose with" `sandbox_mode`.
- Prompt rules in `developer_instructions`.

**Caveats:**
- SUB says subagents inherit the parent sandbox policy and permission mode, and that Codex "reapplies the parent turn's live runtime overrides … such as `/permissions` changes or `--yolo`, even if the selected custom agent file sets different defaults."
- Source (`child_config.rs` `apply_spawn_agent_runtime_overrides`) copies the parent's approval policy, cwd and permission profile onto every child.
- Issue #19399 (open, on Windows) has a comment from 2026-07-28 reporting that `sandbox_mode = "read-only"` in an agent file was ignored, and the child ran `danger-full-access` inherited from the parent.
- **Treat per-agent read-only as best-effort.** Do not run the parent with `--yolo` or full access if you rely on it.

---

## 5. Models and reasoning effort

Sources: https://learn.chatgpt.com/docs/models.md and SUB.

**Current models**

| Model | Use |
|---|---|
| `gpt-6.1-sol` | Recommended default for "complex coding and agentic workflows". Near-Astra performance at lower cost. Use for demanding agents: architect, threat-modeler, reviewer, debugger. |
| `gpt-6-luna` | Fast and low-cost, "for fast, narrowly scoped agents handling clear, repeatable, or high-volume work". Supports effort up to `max` but not `ultra`. |
| `gpt-6-astra` | Strongest model, for the hardest end-to-end work, and costs more. Its config "Light" setting is `low`. |

Other models:
- `gpt-6-sol` is the previous Sol model.
- `gpt-5.6-sol`, `gpt-5.6-terra` and `gpt-5.6-luna` remain available during the rollout.
- **`gpt-5.5` retires from Codex on 2026-10-14.**
- `gpt-5.4` and `gpt-5.4-mini` retired 2026-08-31.
- `gpt-5.3-codex-spark` is deprecated.
- `gpt-6.1-sol` access depends on plan. Enterprise and Edu have it off until an administrator enables it.

**`model_reasoning_effort` values** (CFG): `low`, `medium`, `high`, `xhigh`, `max`, `ultra`.
- "Available levels depend on the model and client."
- The UI labels are Light, Medium, High, Extra High, Max and Ultra. Light is `low` in config.
- SUB suggests starting with `high` for Luna and `low` for Astra. For Sol, use the client default.
- SUB says `ultra` gives the deepest reasoning. The models page says Ultra uses subagents for parallel parts.
- `plan_mode_reasoning_effort` is a separate key for Plan mode.

**Suggested mapping from Claude models**
- opus becomes `gpt-6.1-sol` at `high`, or `xhigh` for the architect and threat-modeler.
- sonnet becomes `gpt-6.1-sol` at `medium`, or `gpt-6-luna` at `high` for narrow, mechanical roles such as the coder on small tasks, or docs.

**Known issues with the per-agent model being ignored** (github.com/openai/codex/issues):

| Issue | State | Summary |
|---|---|---|
| #19399 | open, regression, on Windows | Named agents spawn with the default config: instructions, model and effort are not applied, mainly in the desktop app. The workaround from OpenAI support is to register each agent explicitly with `[agents.<name>] config_file = "<abs path>"` in `~/.codex/config.toml`. That fixes model and effort, **but not `sandbox_mode`**. |
| #32291 | open | In desktop tool-backed sessions, V2 `collaboration.spawn_agent` exposes only `task_name`, `message` and `fork_turns`. No `agent_type` or `model`, so named agents cannot be selected. The same agent works via the CLI or `codex exec`. |
| #26408 | open | A project-scoped `.codex/agents/x.toml` agent is advertised but fails with "agent type is currently not available". The same file works from `~/.codex/agents/`. |
| #23296 | open | V2 subagents sometimes acknowledge, time out or shut down without doing the task. A comment says the spawn-time `model` is dropped when the role file omits `model`. |
| #22250, #15250, #19482, #26868, #16893, #14579 | closed | Related model and role bugs, fixed between March and August 2026. |

**Mitigations:**
- Always set both `model` and `model_reasoning_effort` in each agent file.
- Prefer `~/.codex/agents/`, or explicit `[agents.<name>] config_file` registration, over project `.codex/agents/`.
- Prefer the CLI for the orchestrator on Windows.
- Have each agent echo its role name in its first output line so the orchestrator can detect a wrong-role spawn.

---

## 6. Skill to subagent

**Yes, a skill can direct spawning.**
- SUB, for the app, CLI and IDE: "Codex can also delegate when applicable project or skill instructions request it."
- The `spawn_agent` description permits spawning when "applicable AGENTS.md/skill instructions explicitly ask".
- **No feature flag is needed.** `features.multi_agent` is "stable; on by default", and `agents.enabled` defaults to true.
- Do **not** set `features.multi_agent_v2`, unless you want V2, which is the backend tied to the named-agent bugs.

**Skill format** (https://learn.chatgpt.com/docs/build-skills.md):
- A folder containing `SKILL.md` with frontmatter `name` and `description`.
- Locations: `.agents/skills` (repo, scanned from cwd up to the repo root), `$HOME/.agents/skills` (user), `/etc/codex/skills` (admin), plus system skills.
- Optional `agents/openai.yaml` with `policy.allow_implicit_invocation: false`, which makes the skill run only on explicit `$skill-name` invocation.
- To distribute skills, bundle them as a plugin.
- **Unconfirmed:** whether a plugin can ship custom agent TOML files. The docs mention skills, MCP config and assets only. Agent files are likely installed separately into `~/.codex/agents/`.

**Wording that works well inside the skill**, matching the doc prompt style:
- "Spawn the `architect` agent (agent_type `architect`) with this self-contained task: … Wait for it to finish before continuing."
- "Keep the `coder` agent open; for rework, send it a follow-up message instead of spawning a new one. Close agents when the stage is done."
- Concurrency is capped (6 threads in V1), and completed agents count against the cap until closed. A sequential pipeline should close each stage's agents.
- The orchestrator (root) runs shell commands itself under the parent's sandbox. That works the same way as in Claude Code.

## Not confirmed / gaps

- Which backend (V1 or V2) the CLI, IDE and app expose by default for `gpt-6.1-sol`. It is chosen by the model catalog.
- Whether `sandbox_mode` in an agent file is honoured when the parent uses default permissions. SUB says yes; issue #19399 reports no on Windows.
- Whether agent names containing `:` are accepted.
- Whether plugins can bundle agent files.
- `max_depth` and the default thread counts are confirmed only in source. Current docs omit them.
