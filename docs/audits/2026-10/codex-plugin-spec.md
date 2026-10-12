# Codex plugin packaging: current spec (researched 2026-10-12)

Sources used: primary sources only.
- Docs: `https://developers.openai.com/plugins/build/plugins` (the same page is served at `https://developers.openai.com/codex/plugins/build`, markdown via `.md`), `https://developers.openai.com/codex/plugins`, `https://developers.openai.com/codex/skills`, `https://developers.openai.com/codex/subagents`, and the CLI reference. `https://developers.openai.com/codex/cli/reference` now returns a 308 redirect to `https://learn.chatgpt.com/docs/developer-commands?surface=cli`, which is OpenAI's own docs site.
- Source: `github.com/openai/codex` at commit `6e5f665feb9b71e1500a5721036fbdb8e871f4b0` (2026-10-12). Below, `SRC` stands for `https://github.com/openai/codex/blob/6e5f665feb9b71e1500a5721036fbdb8e871f4b0`.
- Also checked: `https://github.com/openai/skills/blob/main/skills/.system/plugin-creator/references/plugin-json-spec.md`, the reference file used by OpenAI's built-in `$plugin-creator` skill.

---

## 0. Key finding for your repo: Codex already reads the Claude layout

You may not need any new files to get an install working.

- **Marketplace discovery.** Codex looks for these paths in order and uses the first one that exists:
  1. `.agents/plugins/marketplace.json`
  2. `.agents/plugins/api_marketplace.json`
  3. `.claude-plugin/marketplace.json`
  4. `.cursor-plugin/marketplace.json`

  Source: `SRC/codex-rs/core-plugins/src/marketplace.rs#L20-L25`. The docs list `$REPO_ROOT/.claude-plugin/marketplace.json` as "a legacy-compatible marketplace" (https://developers.openai.com/plugins/build/plugins#how-local-marketplaces-work).
- **If both files exist, only the `.agents` one is used.** The test `list_marketplaces_prefers_first_supported_manifest_layout` asserts that only one marketplace is returned (`SRC/codex-rs/core-plugins/src/marketplace_tests.rs#L1121`).
- **Plugin manifest discovery.** Codex first checks root `plugin.json`, and uses it only if its `$schema` is an agent-plugins.org URI. Otherwise it falls back to these paths, in order:
  1. `.codex-plugin/plugin.json`
  2. `.claude-plugin/plugin.json`
  3. `.cursor-plugin/plugin.json`

  Sources: `DISCOVERABLE_PLUGIN_MANIFEST_PATHS` in `codex-rs/exec-server-protocol/src/protocol.rs` (around L51) and `SRC/codex-rs/utils/plugins/src/plugin_namespace.rs#L43`. The docs say: "OpenAI also accepts legacy and Claude-compatible manifests, but new packages should use this format."
- **Your existing files parse.**
  - Your Claude marketplace entry `"source": "./plugins/devpipe"` (a plain string) is accepted.
  - Unknown fields are ignored: `owner` and `description` in the marketplace, and `displayName` and `author` in the legacy manifest. Neither raw struct uses `deny_unknown_fields`.
  - `policy` and `category` default when they are absent.
- **What does NOT carry over:**
  - The 12 `agents/*.md` subagents.
  - `$ARGUMENTS` and `${CLAUDE_PLUGIN_ROOT}` inside skills.
  - The `disable-model-invocation` and `argument-hint` frontmatter keys.
  - Claude tool names such as `subagent_type: "devpipe:agent-smith"` and `AskUserQuestion`.

  See sections 3 and 4.

---

## 1. Marketplace file

### Paths

| Scope | Path | Source |
|---|---|---|
| Repo, documented | `$REPO_ROOT/.agents/plugins/marketplace.json` | https://developers.openai.com/plugins/build/plugins#marketplace-metadata |
| Personal | `~/.agents/plugins/marketplace.json` | same page |
| Legacy (Claude-compatible) | `$REPO_ROOT/.claude-plugin/marketplace.json` | same page, `#how-local-marketplaces-work`; `marketplace.rs#L20-L25` |
| Also accepted, undocumented | `.agents/plugins/api_marketplace.json`, `.cursor-plugin/marketplace.json` | `marketplace.rs#L20-L25` |

`source.path` resolves relative to the marketplace root. That is the directory that contains `.agents/` or `.claude-plugin/`, not the directory the JSON file sits in. The docs say: "Codex resolves `source.path` relative to the marketplace root, not relative to the `.agents/plugins/` folder." Source: `resolve_local_plugin_source_path`, `SRC/codex-rs/core-plugins/src/marketplace.rs#L677`.

### Schema

Taken from the serde structs at `SRC/codex-rs/core-plugins/src/marketplace.rs#L997-L1075`.

**Top level**

| Field | Required in code | Notes |
|---|---|---|
| `name` | **yes** | Marketplace identifier. It is the `@marketplace` half of a plugin ID. Allowed characters: ASCII letters, digits, `_`, `-`. No dots. Source: `SRC/codex-rs/core-plugin-common/src/plugin_id.rs#L51` |
| `interface.displayName` | no | Title shown in the plugin browser |
| `plugins` | **yes** | Array of plugin entries |

**Plugin entry**

| Field | Required in code | Values |
|---|---|---|
| `name` | **yes** | Plugin name. ASCII letters, digits, `.`, `_`, `-` |
| `source` | **yes** | A string `"./path"`, or an object (see below) |
| `policy.installation` | no (default `AVAILABLE`) | `AVAILABLE`, `INSTALLED_BY_DEFAULT`, `NOT_AVAILABLE` |
| `policy.authentication` | no (default `ON_INSTALL`) | `ON_INSTALL`, `ON_USE` |
| `policy.products` | no | Product gating list |
| `category` | no | Overrides the manifest's `interface.category` |
| any other keys | no | Flattened into a fallback manifest, used only when the plugin directory has no manifest |

The docs are stricter than the code: "Always include `policy.installation`, `policy.authentication`, and `category` on each plugin entry." Follow the docs.

**`source` forms**

The object form is tagged by its `source` key.

- `"./plugins/x"`: a plain string, local only.
- `{ "source": "local", "path": "./plugins/x" }`: the path must start with `./` and contain no `..`. `"."` or `"./"` means the marketplace root itself.
- `{ "source": "url", "url": "...", "path"?: "...", "ref"?: "...", "sha"?: "..." }`: a Git repository, with the plugin at the repo root or at `path`.
- `{ "source": "git-subdir", "url": "...", "path": "...", "ref"?: "...", "sha"?: "..." }`: a Git repository with the plugin in a subdirectory.
- `{ "source": "npm", "package": "...", "version"?: "...", "registry"?: "https://..." }`: an npm package.

Git URLs may be http(s), ssh, `git@host:...`, `file://`, a relative `./...`, or `owner/repo` GitHub shorthand. If an entry's source can't be resolved, Codex skips that entry with a warning instead of failing the whole marketplace. The docs say: "it skips that plugin entry instead of failing the whole marketplace."

### Example for your repo

This is only needed if you want a Codex-specific file. Otherwise, your existing `.claude-plugin/marketplace.json` already works.

`.agents/plugins/marketplace.json`:

```json
{
  "name": "devpipe-marketplace",
  "interface": { "displayName": "devpipe" },
  "plugins": [
    {
      "name": "devpipe",
      "source": { "source": "local", "path": "./plugins/devpipe" },
      "policy": { "installation": "AVAILABLE", "authentication": "ON_INSTALL" },
      "category": "Developer Tools"
    }
  ]
}
```

Caveat: once this file exists, Codex ignores `.claude-plugin/marketplace.json` in that repo. Keep `name` and the plugin names identical in both files so plugin IDs stay the same (`devpipe@devpipe-marketplace`). Claude Code keeps reading its own file.

Docs examples: https://developers.openai.com/plugins/build/plugins#marketplace-metadata and `#install-a-local-plugin-manually`.

---

## 2. Plugin manifest

There are two supported formats. Source: https://developers.openai.com/plugins/build/plugins#plugin-structure.

### 2a. Portable "Agent Plugins" format (recommended for new packages)

- **Path:** `<plugin>/plugin.json` at the plugin root.
- It is recognised only if `"$schema": "https://agent-plugins.org/schemas/1.0.0/plugin.schema.json"` is present. Sources: `SRC/codex-rs/utils/plugins/src/plugin_namespace.rs#L15`, `agent_plugin_manifest.rs`.
- **Allowed root fields:** `$schema`, `name`, `version`, `description`, `author` (`name`, `email`, `url`), `homepage`, `repository`, `license`, `keywords`, `extensions`. Any other root field is ignored with a warning. Source: `SRC/codex-rs/core-plugins/src/agent_plugin_manifest.rs#L18`.
- **Required:** `$schema` and `name`.
  - `name` rules: lowercase letters, digits, `.` and `-`; at most 64 characters; no `--` or `..`; must start and end with an alphanumeric (`is_valid_agent_plugin_name`).
  - `version` defaults to `"1.0.0"` when it is missing (`SRC/codex-rs/core-plugins/src/store.rs#L31`).
  - A `null` value for an optional field is an error.
- **Components come from fixed paths. They are not declared in the manifest.**
  - Skills: `./skills/`.
  - MCP servers: `./mcp.json`, which takes a `$schema` of `https://agent-plugins.org/schemas/1.0.0/mcp.schema.json` and an `mcpServers` map. Each server sets `type`, for example `streamable-http`, and `url`.

  Source: `agent_plugin_manifest.rs#L169`. The docs say: "Portable packages discover skills from the root `skills/` directory, so the manifest doesn't need a `skills` field."
- **OpenAI-specific settings** live in `extensions["com.openai"]`:
  - `apps`: path to `./.app.json`.
  - `hooks`: a path, an array of paths, an inline object, or an array of inline objects.
  - `onboardingSkill`: for example `./skills/setup/SKILL.md`.
  - `interface`: `displayName`, `shortDescription`, `longDescription`, `developerName`, `category`, `capabilities`, `websiteURL`, `privacyPolicyURL`, `termsOfServiceURL`, `defaultPrompt` (at most 3 entries, each at most 128 characters), `brandColor`, `composerIcon`, `logo`, `logoDark`, `screenshots`.

  If this object is present, it replaces any `.codex-plugin/plugin.json` overlay; the two are not merged.
- Plugins in the portable format do **not** get command-to-skill migration, and `apps` is ignored in `load_plugin_apps`. Source: `loader.rs`.

Minimal example (docs, `#create-a-plugin-manually`):

```json
{
  "$schema": "https://agent-plugins.org/schemas/1.0.0/plugin.schema.json",
  "name": "devpipe",
  "version": "0.4.0",
  "description": "Specialist SDLC pipeline skills.",
  "author": { "name": "Kahlil Morrison" },
  "keywords": ["sdlc", "pipeline"]
}
```

Warning: a root `plugin.json` with this `$schema` takes priority over `.claude-plugin/plugin.json` for Codex only. Claude Code does not read the root file.

### 2b. Legacy or compatibility format: `.codex-plugin/plugin.json` (or `.claude-plugin/plugin.json`)

The parser is `RawPluginManifest` at `SRC/codex-rs/core-plugins/src/manifest.rs#L50-L73`. It uses camelCase keys, and every field is optional.

| Field | Type | Meaning |
|---|---|---|
| `name` | string | Plugin ID and skill namespace. If empty, the directory name is used |
| `version` | string | Trimmed. If missing, it is `"local"` |
| `description` | string | |
| `keywords` | string[] | |
| `skills` | `"./path"` or `["./a", "./b"]` | If absent, defaults to `./skills/` when that directory exists (`loader.rs#L1095`) |
| `mcpServers` | `"./.mcp.json"` or an inline object | Default `./.mcp.json` |
| `apps` | `"./.app.json"` | Default `./.app.json` |
| `hooks` | path, paths, inline object, or inline objects | Default `./hooks/hooks.json` |
| `commands` | path or paths | Default `./commands`. Converted to skills at install time (see section 4) |
| `interface` | object | Same keys as 2a |
| `extensions["com.openai"].onboardingSkill` | path | |

- **There is no `agents` field.** Claude's `agents` key is silently ignored.
- Every path must start with `./`, must not contain `..`, and must stay inside the plugin root. A path that breaks these rules is ignored with a warning (`manifest.rs#L607`).

Docs: the scaffold `.codex-plugin/plugin.json` "declares `skills: "./skills/"`" (https://developers.openai.com/plugins/build/plugins#plugin-creator-output).

### Does `version` gate updates?

Yes for automatic refresh. No for an explicit marketplace upgrade.

- Installed plugins live at `~/.codex/plugins/cache/$MARKETPLACE_NAME/$PLUGIN_NAME/$VERSION/` (docs, `#how-local-marketplaces-work`). `$VERSION` is the manifest `version`. It falls back to `local` for the legacy format, or `1.0.0` for the portable format (`store.rs#L425`).
- The background cache refresh runs in `IfVersionChanged` mode. It skips reinstalling when the active version equals the manifest version (`SRC/codex-rs/core-plugins/src/loader.rs#L691`).
- After `codex plugin marketplace upgrade` changes a marketplace, Codex calls `refresh_non_curated_plugin_cache_force_reinstall_detailed`. That reinstalls the configured plugins from the upgraded roots even when the version is unchanged (`SRC/codex-rs/core-plugins/src/manager.rs#L2995`). There is also a test named `refresh_non_curated_plugin_cache_force_reinstalls_current_local_version`.
- **Practical advice:** bump `version` on every release, exactly as in Claude Code.
- **Unconfirmed:** whether and how often Codex auto-upgrades Git marketplaces in the background. An "auto-upgrade" code path exists in `marketplace_upgrade.rs`, but I did not trace its schedule or config key.

---

## 3. Custom subagents in a plugin

**Not supported.**

- **No plugin hook for agents.** The plugin loader handles skills, MCP servers, apps, hooks and commands only (`loader.rs#L71-L75`; `manifest.rs#L50-L73`). Neither the plugins docs nor the subagents docs mention agents inside plugins. The plugins docs list a plugin's parts as "Skills", "MCP servers", "Browser extensions" and "Hooks" (https://developers.openai.com/codex/plugins).
- **Where custom agents load from.** Codex reads them only from config layers:
  - `<config_folder>/agents/**/*.toml` (scanned recursively), where the folder is `~/.codex` or a trusted project's `.codex`.
  - `[agents.<role>]` tables in `config.toml`, with `description`, `config_file` and `nickname_candidates`.

  Source: `SRC/codex-rs/agent-roles/src/loader.rs#L78`; `discovery.rs`.
- **What the docs say:** "add standalone TOML files under `~/.codex/agents/` for personal agents or `.codex/agents/` for project-scoped agents" (https://developers.openai.com/codex/subagents#custom-agents).

### Agent file schema

- **Required:** `name`, `description`, `developer_instructions`.
- **Optional:** `nickname_candidates`, plus any `config.toml` key, such as `model`, `model_reasoning_effort`, `sandbox_mode`, `mcp_servers` and `[[skills.config]]`.
- **Unknown keys are rejected.** The struct uses `#[serde(deny_unknown_fields)]` (`SRC/codex-rs/agent-roles/src/agent_role_config.rs#L21`).

Example (docs):

```toml
name = "reviewer"
description = "PR reviewer focused on correctness, security, and missing tests."
model_reasoning_effort = "high"
sandbox_mode = "read-only"
developer_instructions = """
Review code like an owner. ...
"""
```

### Naming and references

- Agents have no namespace. The TOML `name` field is the identity.
- If two agents in the same config layer share a name, Codex warns about the duplicate.
- A custom agent named the same as a built-in (`default`, `worker`, `explorer`) overrides the built-in.
- Agents are spawned by asking in plain language, for example "Have reviewer ...". There is no `subagent_type`-style parameter. Source: https://developers.openai.com/codex/subagents.
- **Suggestion:** use a prefix such as `devpipe_architect` to avoid clashes. Placing the files in a `~/.codex/agents/devpipe/` subfolder also works, because the scan is recursive.

### How to ship agents with the plugin anyway (workarounds; none are officially documented)

1. **A plugin skill that copies files.** For example, a `devpipe:install-agents` skill whose SKILL.md tells Codex to copy `../../codex-agents/*.toml` into `~/.codex/agents/devpipe/` or into the project's `.codex/agents/`. Writing outside the workspace needs sandbox approval.
2. **An onboarding skill.** Point `extensions["com.openai"].onboardingSkill` at that install skill, so it runs during plugin setup (docs, `#add-an-onboarding-skill`).
3. **A `SessionStart` hook.** It would run `${PLUGIN_ROOT}/scripts/install-agents.*`. Drawbacks: the user must trust each hook first, plugins with hooks aren't eligible for the public directory, and the docs describe hooks as supported for manually installed Codex desktop plugins.
4. **A config entry.** `[agents.<role>] config_file = "..."` in `config.toml` can point at any file. But the plugin cache path contains the version, so the path breaks on every bump. Not recommended.

There is also Codex's "external agent migration" feature. It converts `~/.claude/agents/*.md` into `~/.codex/agents/*.toml` (`codex-rs/external-agent-migration/src/subagents.rs`). It applies to user and project `.claude/agents` directories, not to plugins. I did not confirm how a user triggers it.

---

## 4. Skills in plugins

- **Format.**
  - Layout is `skills/<skill-name>/SKILL.md` with YAML frontmatter.
  - Required keys: `name` and `description`.
  - Optional: `metadata.short-description`. The parser reads only these keys (`SRC/codex-rs/skills/src/parser.rs#L7-L20`).
  - `name` can be at most 64 characters. If it is missing, the directory name is used. A missing `description` is an error.
  - Every other key is ignored, including `disable-model-invocation`, `argument-hint`, `allowed-tools` and `model`.

  Docs: https://developers.openai.com/codex/skills.
- **Extra settings go in a separate file.** Per-skill UI, policy and dependencies live in `skills/<name>/agents/openai.yaml`. The Codex equivalent of `disable-model-invocation: true` is:

  ```yaml
  policy:
    allow_implicit_invocation: false
  ```

  Docs: https://developers.openai.com/codex/skills#optional-metadata. This `agents/` folder inside a skill has nothing to do with subagents.
- **Namespacing.** A plugin skill's qualified name is `<plugin-name>:<skill-name>`, for example `devpipe:ship` (`format!("{namespace}:{base_name}")`, `SRC/codex-rs/ext/skills/src/loader/environment.rs#L259`). The docs say the plugin `name` is used "as the plugin identifier and component namespace."
- **Invocation.**
  - Explicit: in Codex CLI or the IDE, run `/skills` or type `$` to mention a skill. In ChatGPT and the desktop app, type `@`. Implicit: Codex matches on `description`.

    Sources: https://developers.openai.com/codex/skills#how-chatgpt-and-codex-use-skills; https://developers.openai.com/codex/plugins.
  - Skills become available in a **new** session after install.
  - Skills are not slash commands. `/devpipe:ship` does not exist in Codex.
  - **Not verified end to end:** that the CLI shows the mention as `$devpipe:ship`. I inferred this from the qualified name.
- **Arguments.**
  - There is **no `$ARGUMENTS` expansion.** The skills code has no substitution. The command migrator explicitly treats `$ARGUMENTS`, `$1` and similar, `{{ }}`, ``!` `` and `@file` as "unsupported" and skips such commands (`SRC/codex-rs/core-plugins/src/command_migration.rs#L418`).
  - Whatever the user types after the mention is ordinary prompt text. Rewrite skills to say something like "the user's request (the rest of their message) is ...".
- **Referring to sibling files.**
  - There is **no `${PLUGIN_ROOT}` substitution in SKILL.md.** `PLUGIN_ROOT`, `PLUGIN_DATA` and the `CLAUDE_PLUGIN_ROOT`/`CLAUDE_PLUGIN_DATA` aliases are environment variables for **hook commands only** (docs, `#bundled-mcp-servers-and-lifecycle-hooks`).
  - Codex gives the model each skill's absolute `SKILL.md` path, and its system prompt says: "When `SKILL.md` references relative paths (e.g., `scripts/foo.py`), resolve them relative to the directory containing that expanded `SKILL.md`" (`SRC/codex-rs/ext/skills/src/catalog_prompt.rs#L29`).
  - So use relative paths such as `../../stacks/python.md` and `../../agents/`.
  - Installation copies the whole plugin directory recursively into the cache, so `stacks/` will be there (`store.rs`, `copy_dir_recursive`).
- **Claude-style `commands/`.** These apply to the legacy format only. At install time, each `commands/*.md` is converted to a skill under `.codex-plugin/migrated-command-skills/`. The conversion requires a frontmatter `description` and at most 4,000 bytes, and skips any template that uses `$ARGUMENTS` (`command_migration/plugin.rs#L16-L17`). This is not relevant to devpipe, which has no `commands/`.

---

## 5. CLI lifecycle

Sources: https://learn.chatgpt.com/docs/developer-commands?surface=cli (the `codex plugin` and `codex plugin marketplace` tables), https://developers.openai.com/plugins/build/plugins#add-a-marketplace-from-the-cli, `SRC/codex-rs/cli/src/plugin_cmd.rs#L62-L80`, `SRC/codex-rs/cli/src/marketplace_cmd.rs#L44-L58`.

**Marketplaces**

```bash
codex plugin marketplace add <source> [--ref REF] [--sparse PATH]... [--json]
#   <source> = owner/repo | owner/repo@ref | https://host/x.git | ssh/git@ URL | ./local-root
codex plugin marketplace list [--json]
codex plugin marketplace upgrade [marketplace-name] [--json]   # refresh one or all *Git* marketplaces
codex plugin marketplace remove <marketplace-name> [--json]
```

**Plugins**

There is no `install`, `update`, `uninstall` or `validate` subcommand.

```bash
codex plugin add <plugin[@marketplace]> [--marketplace|-m NAME] [--json]    # install
codex plugin list [--marketplace|-m NAME] [--available --json] [--json]
codex plugin remove <plugin[@marketplace]> [--marketplace|-m NAME] [--json] # uninstall + delete cache
```

- **Interactive:** `/plugins` in the TUI lets you browse, install and uninstall. Press Space to enable or disable a plugin.
- **Updating:** there is no per-plugin update command. Run `codex plugin marketplace upgrade [name]`, which re-pulls the marketplace and force-reinstalls the installed plugins from it (section 2). Then start a new session.
- **Per-project enable/disable:** add `[plugins."devpipe@devpipe-marketplace"] enabled = true|false` to `.codex/config.toml`.

For your repo:

```bash
codex plugin marketplace add https://github.com/<you>/ai-dev-pipeline.git   # or <you>/ai-dev-pipeline
codex plugin add devpipe@devpipe-marketplace
codex plugin marketplace upgrade devpipe-marketplace   # later, to pull a new version
```

### Private GitHub repo over HTTPS

This is not documented, so the following comes from reading the source.

- Codex runs the system `git` binary with `GIT_TERMINAL_PROMPT=0` (`SRC/codex-rs/core-plugins/src/marketplace_add/install.rs#L117`). There is no Codex-side token setting.
- A private HTTPS repo therefore works only if git can authenticate without a terminal prompt. Examples: a credential helper such as Git Credential Manager on Windows, or a credential already cached for github.com.
- The alternative is an SSH URL (`git@github.com:you/repo.git`) with a loaded key.
- Inferred, not tested: whether Git Credential Manager's GUI pop-up still appears when `GIT_TERMINAL_PROMPT=0` is set.
- For npm plugin sources, the docs say "registry authentication comes from its configuration."

---

## 6. Validator

**There is no official validator command.**

- The CLI's only plugin subcommands are `add`, `list`, `remove` and `marketplace {add,list,upgrade,remove}` (`plugin_cmd.rs#L62-L80`).
- The docs describe no validation command.
- OpenAI's `plugin-creator` skill (in openai/skills and openai/plugins) ships only `scripts/create_basic_plugin.py`, a scaffolder, and no validator.
- The closest available checks:
  - `codex plugin marketplace add ./` against a local checkout. This runs `validate_marketplace_root`, which parses the marketplace and errors on a bad file.
  - Then `codex plugin list --available --json` to confirm the entry resolved.
  - Then `codex plugin add devpipe@<marketplace>`, which fails with "missing or invalid plugin.json" if the manifest is bad.
  - Codex logs path-rule violations as `tracing::warn!` messages, which are not visible errors.
- The skill-creator system skill includes `quick_validate.py` for SKILL.md files only (`codex-rs/skills/src/assets/samples/skill-creator/scripts/quick_validate.py`).

---

## Flags / not confirmed

- The schedule and config key for background Git marketplace auto-upgrade.
- The exact CLI mention syntax for plugin skills (`$devpipe:ship`). It is inferred from source, not tested in a TUI.
- Private-repo auth behaviour with Git Credential Manager's GUI under `GIT_TERMINAL_PROMPT=0`.
- Whether plugin hooks run in Codex CLI or only in the desktop app. The docs wording is ambiguous.
- How users trigger the external-agent-migration feature (Claude agents to Codex TOML).
- The docs say "Always include" `policy` and `category`. The code defaults them. Treat them as required for forward compatibility.
