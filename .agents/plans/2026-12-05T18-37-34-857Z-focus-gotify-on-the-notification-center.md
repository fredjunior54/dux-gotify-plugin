# Focus Gotify on the notification center

## Goal and assumptions

Make the Gotify settings page work in Dux Shell 2.1.2, display the bundled Gotify logo in the settings content, and temporarily stop exposing a bar widget. Keep the resident WebSocket, automatic notification center, and existing Gotify behavior. Keep changes inside the plugin repository; do not patch the installed Dux Shell or edit the user's bar configuration.

## Findings

- `plugin.json` currently registers a `composite` plugin with a `daemon` and a `widget`, and declares `dankbar-widget`. That is why Gotify is available in Bar Settings. The installed Dux Shell supports the `daemon` type with a singular `component`; its `quickshell/PLUGINS/WallpaperWatcherDaemon/plugin.json` is the shipped example.
- `GotifySettings.qml` inherits the required `pluginId` property from Dux's `quickshell/Modules/Plugins/PluginSettings.qml` but leaves it unset. `quickshell/Modules/Settings/Widgets/PluginSettingsHost.qml` loads the settings by URL and only assigns `pluginService` and, optionally, `popoutService` after creation; it does not supply `pluginId`. The shipped daemon's `WallpaperWatcherSettings.qml` sets its own ID. This explains why directly creating the component with test-injected properties can pass while the real page displays `Failed to load settings`.
- Dux owns the exact page title and the adjacent enable row shown in the screenshot. In `quickshell/Modules/Settings/PluginSettingsPage.qml`, the row uses `iconName` from the manifest, and `quickshell/DCommon/Widgets/DIcon.qml` renders a font glyph, not an SVG path. There is no plugin-provided SVG slot next to the page title on 2.1.2. Keep the native bell there and put `assets/gotify.svg` next to a Gotify heading at the top of the plugin-owned Settings content, rather than inserting an unsupported path in `plugin.json` or modifying Dux itself.

## Implementation

1. In `GotifySettings.qml`, set `pluginId: "gotify"` following the native example. Add a small heading with the existing SVG and `Gotify` text using native Dux typography and spacing. Preserve the server URL, masked client token, show/hide control, and Apply behavior. Do not add settings keys.
2. In `plugin.json`, change the plugin to `type: "daemon"`, register `./GotifyDaemon.qml` as `component`, and remove the widget capability and registration. Keep `GotifyWidget.qml` unregistered so the bar integration can be restored later. In `GotifyDaemon.qml`, add a single native Quickshell `IpcHandler` action so `dms ipc call gotify toggle` opens or closes the center on the focused monitor without a bar widget; reuse `toggleCenter`. Keep `plugins toggle gotify` reserved for enabling or disabling the plugin. Do not add an automatic bar layout migration; if needed, the user can remove a previous Gotify entry in Bar Settings.
3. Update `README.md` and `AGENTS.md` to describe the daemon-only phase, automatic opening, and the manual IPC command. In the README's Use section, show `dms ipc call gotify toggle` as a copy-ready command and explicitly tell users to bind it to their preferred keyboard shortcut in their Wayland compositor. Clarify that it toggles the center, not the plugin, and does not require a bar widget. Do not modify the user's keybindings. Load the README skill before editing. Run `./scripts/bump-version.sh` once to synchronize the patch version, then review and stage only intended files, write an American English Conventional Commit with an emoji, and push.

## Verification

- Validate the manifest and run `qmllint` with the installed Dux and Quickshell imports. Load the plugin in an isolated Dux 2.1.2 profile and open the **actual Dux Settings plugin page**, not just the settings component directly. Check that the Gotify SVG and both fields render, Apply saves both values, and the token remains masked by default. Use disposable credentials and do not print them.
- Confirm Gotify still enables, the daemon loads once, and Gotify is not offered as a bar widget. Verify `dms ipc call gotify toggle` opens and closes the center and that an incoming test message still opens the center and follows the existing timeout. Confirm the manifest and README show the same new patch version and that unrelated shell settings were untouched.

## Execution notes

- Testing Apply in the actual Dux Settings page exposed a second issue: saving the URL fires the settings-change signal synchronously, which resets the unsaved token field. Capture both values before saving either one. This keeps the existing two settings and allows the daemon to reconnect with the submitted values.
- Verified on Dux Shell 2.1.2 in a nested Niri session with disposable Gotify 3.2.0 credentials. The settings page rendered the bundled SVG and both fields, masked the token, and saved both values when Apply was clicked. The daemon used one stream, `dms ipc call gotify toggle` opened and closed the slideout, and a live message opened it and dismissed it after the timeout. Gotify was not listed in the bar's Add Widget search.

## Limit

Replacing the bell or placing an SVG next to the exact native title marked in the screenshot would require a Dux Shell change outside this iteration. Do not ship a shell patch or a substitute glyph as the Gotify logo.
