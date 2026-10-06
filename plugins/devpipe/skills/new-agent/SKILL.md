---
name: new-agent
description: Create a new specialist subagent or stack pack to the devpipe standard, using the agent-smith meta-agent. Use when you want to add a new specialist (e.g. perf-profiler, UI designer, data-migration expert) or support a new language or platform.
argument-hint: "<what the new agent or stack pack should do>"
disable-model-invocation: true
---

# Create a new devpipe agent

Request: `$ARGUMENTS`

1. Ask the human (one AskUserQuestion call) where the new file should live:
   - **This project only**: `.claude/agents/` in the current project. Good for experimenting. (Stack packs can't go here; they only work from the plugin.)
   - **Add to devpipe permanently**: ask for the path to their **devpipe source repo** (the git clone, e.g. `.../ai-dev-pipeline/plugins/devpipe`), not the installed copy under `~/.claude/plugins/cache`, which is overwritten on update.
2. Invoke `subagent_type: "devpipe:agent-smith"` with a self-contained brief: the request verbatim, the target location, and "Existing devpipe agents to match for style: ${CLAUDE_PLUGIN_ROOT}/agents/. Existing stack packs: ${CLAUDE_PLUGIN_ROOT}/stacks/." Wait for its result.
3. If agent-smith returns `needs-input`, ask the human its questions in one call and re-invoke with the answers.
4. Read the new file and show the human its frontmatter (name, description, tools, model, any effort/maxTurns) and its pipeline fit. Point out anything that looks over-privileged, such as `Edit` on a reviewer.
5. Tell the human how to load it:
   - **Project agent**: picked up within seconds, with no restart, unless `.claude/agents/` didn't exist when the session started; then restart the session.
   - **Plugin addition**: run `claude plugin validate <path-to-plugin>`. If devpipe was installed from a marketplace added from a local path, the plugin loads in place, so `/reload-plugins` (or a new session) is enough. If it was installed from a git remote: commit and push, bump `version` in `.claude-plugin/plugin.json` (a pinned version stops updates reaching other machines), then on each machine run `claude plugin marketplace update devpipe-marketplace`, `claude plugin update devpipe@devpipe-marketplace` and `/reload-plugins`.
   - **Pipeline stage or stack pack**: `skills/ship/SKILL.md` in the source repo needs the new stage (with the tiers it runs in), or the new pack added to the pack list and detection notes. Offer to draft that edit.
