# AGENTS.md

## Project

- This is a native Dux Shell daemon plugin written in QML for Quickshell. The plugin ID is `gotify`; the minimum supported Dux Shell version is declared in `plugin.json`. Use American English for project artifacts and UI copy.
- `plugin.json` registers the daemon and settings. Its `version` field is the source of truth; `README.md` displays the same version.
- `GotifyDaemon.qml` owns the single WebSocket, asynchronous REST requests, automatic slideout, and `dms ipc call gotify toggle` action. `GotifyCenter.qml` renders the slideout content. `GotifySettings.qml` uses Dux's native plugin settings. The plugin does not register a bar widget.

## Implementation

- Treat the official [Dux Shell plugin development guide](https://duxlabs.dev/docs/dms/plugin-development) and upstream plugin development references as canonical. Consult them before changing any Dux-facing behavior, including components, theme tokens, layout, settings, IPC, and manifest metadata. Verify every API or token used against the minimum supported Dux release and the current upstream source; if they differ, test the affected behavior in an isolated profile before claiming compatibility. Prefer documented native APIs over custom replacements. Reuse Dux components, semantic theme colors, settings, and notification sound.
- Keep Gotify as the only durable source of messages and applications. Do not add an external daemon, a local message database, or periodic message polling. Follow the [Gotify API reference](https://gotify.net/api-docs); history's `since` cursor points to older messages.
- Store credentials in `GOTIFY_URL` and `GOTIFY_CLIENT_TOKEN`. `NOTIFICATION_CENTER_POSITION` is independent: `right` (default) or `left`. Keep the side when revoking and preserve credentials, drafts, and connection state when changing sides. `NOTIFICATION_CENTER_BACKGROUND` is `default` or `transparent` and must not affect credentials or placement. Use Dux's slideout backdrop API and keep the Connected effect native. Inherit the normal timeout for an unattended slideout; pointer entry cancels it and pointer exit dismisses after a short grace period. Never log client tokens, authenticated stream URLs, or raw authenticated responses. Do not commit credentials or Dux settings files.
- Keep repository metadata in `plugins/gotify.json` for Dux's native source link. Do not duplicate the link in the plugin's Settings form or patch the shell.
- Keep one newest-first timeline for all applications. Use native hover colors.

## Verification

- For QML changes, run `qmllint` with the Dux and Quickshell import paths and check the plugin with `dms ipc call plugins reload gotify` in an isolated or disposable profile.
- Use disposable Gotify clients and applications for network and deletion tests. For slideout changes, check both sides, live previews, hover, and position persistence across Revoke. For changes to connection handling, check live delivery, reconnection, pagination, and that multiple widget instances share one stream. Run `git diff --check` before committing.

## Installation

- Install from the official Dux Shell plugin registry with `dms plugins install gotify`; do not instruct users to add this repository as a separate registry. Dux checks updates by reading the `origin` remote of the installed plugin directory without an SSH agent, so that directory must use an HTTPS URL.

## Versioning and delivery

1. At the end of every iteration that changes source code or documentation, review and stage only the intended changes. Keep any other files that display the version in sync. Only the project owner can change the major or minor version.
2. Run `./scripts/bump-version.sh "fix: recover missed notifications 🔔"` once with a short American English Conventional Commit subject that describes the work and includes a relevant emoji. The script increments the patch in `plugin.json`, synchronizes `README.md`, commits the staged changes, and creates an annotated `vMAJOR.MINOR.PATCH` tag on that commit.
3. Push the branch and that specific tag together (for example, `git push --atomic origin main v0.1.9`). Do not push all tags or replace existing tags. If the push fails, report it and stop. GitHub Actions publishes a release with generated notes for each pushed version tag; confirm the workflow and release after pushing.
