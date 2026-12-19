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
- Documented Qt Quick animation APIs are allowed. Prefer documented Dux animation APIs when they fit. Use semantic theme colors and respect Dux motion preferences, including reduced motion.

## Verification

- For QML changes, run `qmllint` with the Dux and Quickshell import paths and check the plugin with `dms ipc call plugins reload gotify` in an isolated or disposable profile.
- Use disposable Gotify clients and applications for network and deletion tests. For slideout changes, check both sides, live previews, hover, and position persistence across Revoke. For changes to connection handling, check live delivery, reconnection, pagination, and that multiple widget instances share one stream. Run `git diff --check` before committing.

## Installation

- Install from the official Dux Shell plugin registry with `dms plugins install gotify`; do not instruct users to add this repository as a separate registry. Dux checks updates by reading the `origin` remote of the installed plugin directory without an SSH agent, so that directory must use an HTTPS URL.

## Versioning and delivery

At the end of every iteration that changes source code or documentation, no matter how small, the assistant completes the following delivery steps:

1. Run `./scripts/bump-version.sh` once to increment only the patch. Only the project owner may change the major or minor version.
2. Read `.version` from `plugin.json` as the source of truth. Verify that `README.md` and any other files or plugin UI that display the release version match it. Do not change `requires_dms` as part of a release bump.
3. Validate the change, review the diff, stage only the intended files, verify the staged paths, and commit with a descriptive Conventional Commit subject in American English.
4. Push the branch. If the push fails, report it and stop before tagging.
5. Create and push the matching annotated `vMAJOR.MINOR.PATCH` tag on the exact commit pushed for the bump. GitHub Actions publishes the corresponding GitHub Release as **Latest**. Verify that the tag points to the intended commit and that GitHub lists the matching release as **Latest**. If tagging or publication fails, report the failure and do not claim that the release is complete.
