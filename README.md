<p align="center">
  <img src="assets/dux-gotify-plugin-logo.png" alt="dux-gotify-plugin logo">
</p>

<h1 align="center">dux-gotify-plugin</h1>

<p align="center"><strong>Version 0.1.9</strong></p>

> A Gotify notification center for Dux Shell.

This **Dux Shell daemon plugin** shows live Gotify notifications in a native slideout. It uses one WebSocket connection across all monitors, with no bar widget, external service, or local message database. Message history stays on the Gotify server.

<p align="center">
  <img src="assets/screenshots/screenshot-central.jpg" alt="Gotify notification center in Dux Shell showing live messages and the Clear all button">
</p>

## 📦 Install

Requires **Dux Shell 2.1.2** or later and the **Qt WebSockets** QML module (`qt6-websockets` on Arch Linux). Tested with Dux Shell 2.1.2.

Install the plugin from source (Bash):

```bash
git clone https://github.com/fredjunior54/dux-gotify-plugin.git
cd dux-gotify-plugin
mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}/dms/plugins"
ln -s "$PWD" "${XDG_CONFIG_HOME:-$HOME/.config}/dms/plugins/gotify"
```

Open **Dux Settings → Plugins** and enable **Gotify**. If the plugin does not appear, reopen Dux Settings. If you installed an earlier version, you can remove the old Gotify widget in **Bar Settings**.

To show the clickable GitHub link under Dux's **Plugin details**, optionally register the [Gotify repository](https://github.com/fredjunior54/dux-gotify-plugin) with Dux:

```bash
dms registry add gotify https://github.com/fredjunior54/dux-gotify-plugin.git
```

Keep the existing plugin symlink. Open the **Plugins** list in Dux Settings to refresh registry metadata, then open **Gotify → Plugin details**.

## ⚙️ Configure

In **Dux Settings → Plugins → Gotify**, enter the **Gotify server URL** and a **client token** from Gotify's **Clients** page, then select **Apply**. Use the final HTTPS URL, including any deployment subpath. **Apply** tests both the API and the WebSocket before saving. If the test fails, the form shows what to check and keeps your draft for another attempt. Successful setup starts live notifications without restarting Dux Shell. HTTP is supported for local testing but does not protect credentials or messages in transit.

Once configured, select **Revoke** to disconnect and clear the saved token from this Dux profile. The server URL and panel position are retained, and the token remains valid on Gotify and other devices. The plugin does not use the network again until it is configured.

Dux stores the token in `plugin_settings.json` in plain text; the password field only masks it on screen. Keep that file private. The Gotify WebSocket uses a query parameter for authentication, so keep query strings out of server and proxy access logs.

Set **Notification center position** to **Right** (the default) or **Left** in the Gotify plugin settings. It applies immediately without reconnecting and does not change Dux's global popup position.

Set **Notification center background** to **Dux default** (the default) or **Transparent**. Transparent removes the panel backdrop without fading card surfaces or text. Dux's **Connected** surface effect uses a shared background and takes precedence. Revoking credentials does not reset either display preference.

## 🔔 Use

To open or close the notification center, run:

```bash
dms ipc call gotify toggle
```

This opens the center on the focused monitor or closes it if it is already open. It does not disable the plugin or require a bar widget.

- A live message opens a preview and plays the Dux notification sound, subject to the shell's sound and mute settings. The center closes after the Dux normal notification timeout if left unattended, whether opened automatically or by shortcut (five seconds if the Dux timeout is disabled). Moving the pointer over the center cancels the timeout. Move it away or press the shortcut again to close.
- The center shows messages from **all applications**, newest first. Hover over any card to highlight it. A new live message briefly accents the border of its card; opening or paging through history does not replay the effect.
- Select **Load older messages** for more history. The trash icon deletes one message. **Clear all** deletes all messages from the server after confirmation.
- Messages marked as Markdown by the sender are rendered as Markdown. Application icons refresh when the center opens or reconnects.

### ⌨️ Set a keyboard shortcut

Configure the shortcut in your **Wayland compositor**, not in Dux Settings. For **Niri**, add this line inside the existing `binds { ... }` block in `~/.config/niri/config.kdl`:

```kdl
Mod+G { spawn "dms" "ipc" "call" "gotify" "toggle"; }
```

Save the file and press **Mod+G** to open the center. Press it again to close it. If that combination is already taken, choose a different one. In another compositor, bind the same `dms ipc call gotify toggle` command using its shortcut settings.

## 🛠️ Development

Use a disposable Gotify client and application. Send a test notification and check that the preview opens and dismisses after the notification timeout. Then run `dms ipc call gotify toggle` to open the center and confirm that the message appears in history. Temporarily interrupt the plugin's connection to the test server, send a message during the interruption, then verify that it appears in history after reconnecting without a new alert. Test deletion only with disposable messages.

To reload the plugin after editing its files:

```bash
dms ipc call plugins reload gotify
```

Run `qmllint` on the changed QML files with import paths for the matching Dux Shell release and Quickshell. Use an isolated Dux profile for interactive testing.

See the [Dux Shell plugin development guide](https://duxlabs.dev/docs/dms/plugin-development) for manifest and plugin API details.

## 📄 License

The plugin source is licensed under the [MIT License](LICENSE). Gotify and Dux Shell branding belongs to its respective owners.
