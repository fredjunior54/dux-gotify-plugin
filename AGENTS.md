# AGENTS.md

## Project

- This is a native Dux Shell composite plugin written in QML for Quickshell. The plugin ID is `gotify`; the minimum supported Dux Shell version is declared in `plugin.json`. Use American English for project artifacts and UI copy.
- `plugin.json` registers the daemon, bar widget, and settings. Keep the version shown in `README.md` in sync with the manifest.
- `GotifyDaemon.qml` owns the single WebSocket, asynchronous REST requests, and shared state. `GotifyWidget.qml` reads that state from each bar instance. `GotifyCenter.qml` renders the native slideout content. `GotifySettings.qml` uses Dux's native plugin settings.

## Implementation

- Follow the [Dux Shell plugin development guide](https://duxlabs.dev/docs/dms/plugin-development) and check the installed shell or the matching release source before using a Dux API. Reuse Dux components, semantic theme colors, settings, and notification sound.
- Keep Gotify as the only durable source of messages and applications. Do not add an external daemon, a local message database, or periodic message polling. Follow the [Gotify API reference](https://gotify.net/api-docs); history's `since` cursor points to older messages.
- Keep the plugin's settings to `GOTIFY_URL` and `GOTIFY_CLIENT_TOKEN`. Inherit panel placement and the notification timeout from Dux. Never log client tokens, authenticated stream URLs, or raw authenticated responses. Do not commit credentials or Dux settings files.

## Verification

- For QML changes, run `qmllint` with the Dux and Quickshell import paths and check the plugin with `dms ipc call plugins reload gotify` in an isolated or disposable profile.
- Use a disposable Gotify client and application for network and deletion tests. For changes to connection handling, check live delivery, reconnection, pagination, and that multiple widget instances share one stream. Run `git diff --check` before committing.
