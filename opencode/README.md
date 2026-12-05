# OpenCode configuration (dotfiles)

## Model profiles: active-profile source of truth

The profile plugin exists in two places:

- global: `~/.config/opencode/plugins/profile/` (plugin id `profile-global`),
- project-local: e.g. `slovo-propovedi-mobile/.opencode/plugins/profile/`
  (plugin id `profile`).

Each plugin keeps its active profile name in its own plugin-scoped KV entry
(`plugin:profile-global:activeProfile` vs `plugin:profile:activeProfile`).
The global plugin yields command/agent-pin registration to a project-local
setup, but it still registers the `session.created` auto-apply (needed because
`opencode acp` loads only the global plugin). It resolves the primary from its
**global** active profile name against the project's profiles directory.

Known limitation: if a profile is switched through the project-local
`/profile` (TUI), only that plugin's storage is updated; ACP/global sessions
keep the previously persisted global primary. There is no cross-plugin storage
API to read the project plugin's value, and writing the project plugin lives in
a separate repository, so a dotfiles-only change cannot make it truly single-
source safely.

Interim rule: after switching a profile in the TUI, also switch it in the
global/ACP context (or keep the global KV value in sync). Long-term fix:
a single shared active-profile source (global KV name) with project files
providing only the model set.
