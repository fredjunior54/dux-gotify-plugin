<p align="center">
  <img src="assets/dux-gotify-plugin-logo.png" alt="dux-gotify-plugin logo">
</p>

<h1 align="center">dux-gotify-plugin</h1>

<p align="center"><strong>Version 0.1.2</strong></p>

> A Gotify notification center for Dux Shell.

This **Dux Shell composite plugin** combines a bar widget and a native notification center. It uses one WebSocket connection across all bars and monitors. Message history stays on the Gotify server, with no external service or local message database.

## 📦 Install

Requires **Dux Shell 2.1.2** or later and the **Qt WebSockets** QML module (`qt6-websockets` on Arch Linux). Tested with Dux Shell 2.1.2.

Install the plugin from source (Bash):

```bash
git clone https://github.com/fredjunior54/dux-gotify-plugin.git
cd dux-gotify-plugin
mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}/dms/plugins"
ln -s "$PWD" "${XDG_CONFIG_HOME:-$HOME/.config}/dms/plugins/gotify"
```

Open **Dux Settings → Plugins**, enable **Gotify**, and add **Gotify** to a bar in **Bar Settings**. If the plugin does not appear, reopen Dux Settings.

## ⚙️ Configure

In **Dux Settings → Plugins → Gotify**, enter the **Gotify server URL** and a **client token** from Gotify's **Clients** page, then select **Apply**. Use the final HTTPS URL, including any deployment subpath. Changes take effect without restarting Dux Shell. HTTP is supported for local testing but does not protect credentials or messages in transit.

Dux stores the token in `plugin_settings.json` in plain text; the password field only masks it on screen. Keep that file private. The Gotify WebSocket uses a query parameter for authentication, so keep query strings out of server and proxy access logs.

## 🔔 Use

- **Right-click** the bar icon to open or close the notification center. The icon uses the active theme's foreground when connected, success color for new messages, and error color when disconnected.
- A live message opens a preview and plays the Dux notification sound, subject to the shell's sound and mute settings. The preview uses the Dux normal notification timeout and stays open while you interact with it. A manually opened center stays open until dismissed.
- Set **Popup Position** in Dux notification settings to **Left** or **Right** to move the center. Positions without a side fall back to the right.
- Filter by application, select **Load older messages** for more history, or delete individual messages. **Clear application messages** and **Clear all** ask for confirmation and delete messages from the server.
- Messages marked as Markdown by the sender are rendered as Markdown. Application icons refresh when the center opens or reconnects.

## 🧪 Verify

Use a disposable Gotify client and application. Send a test notification, check the preview and bar icon, then right-click the icon and confirm that the message appears in history. Temporarily interrupt the plugin's connection to the test server, send a message during the interruption, then verify that it appears in history after reconnecting without a new alert. Test deletion only with disposable messages.

To reload the plugin after editing its files:

```bash
dms ipc call plugins reload gotify
```

See the [Dux Shell plugin development guide](https://duxlabs.dev/docs/dms/plugin-development) for manifest and plugin API details.

## 📄 License

The plugin source is licensed under the [MIT License](LICENSE). Gotify and Dux Shell branding belongs to its respective owners.
