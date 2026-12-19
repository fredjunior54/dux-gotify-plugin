<p align="center">
  <img src="assets/dux-gotify-plugin-logo.png" alt="dux-gotify-plugin logo">
</p>

<h1 align="center">dux-gotify-plugin</h1>

<p align="center"><strong>Version 0.1.31</strong></p>

<p align="center">
  <a href="https://github.com/fredjunior54/dux-gotify-plugin/tags"><img src="https://img.shields.io/github/v/tag/fredjunior54/dux-gotify-plugin?sort=semver&amp;label=version&amp;color=8B5CF6" alt="Latest version tag"></a>
  <a href="#-install"><img src="https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fraw.githubusercontent.com%2Ffredjunior54%2Fdux-gotify-plugin%2Fmain%2Fplugin.json&amp;query=%24.requires_dms&amp;label=Dux%20Shell&amp;color=7C3AED" alt="Minimum Dux Shell version"></a>
  <a href="./LICENSE"><img src="https://img.shields.io/github/license/fredjunior54/dux-gotify-plugin?color=64748B" alt="MIT License"></a>
</p>

> A Gotify notification center for Dux Shell.

This **Dux Shell daemon plugin** shows live Gotify notifications in a native slideout. It uses one WebSocket connection across all monitors, with no bar widget, external service, or local message database. Message history stays on the Gotify server.

https://github.com/user-attachments/assets/2b686419-bdcb-4f85-9f38-3297171680dd

<p align="center">
  <img src="assets/screenshots/screenshot-central.jpg" alt="Gotify notification center in Dux Shell showing live messages and the Clear all button">
</p>

## ✨ Why dux-gotify-plugin

Your homelab, scripts, and services already send alerts to Gotify. Read those alerts right in **Dux Shell** instead of switching to a browser, and open the same panel later to catch up.

The plugin uses **one live connection** across all monitors. There's no polling or separate desktop service, and your message history stays on your Gotify server.

## 🚀 Features

<table>
<tr>
<td width="50%" valign="top">

**🔔 Live previews**<br />
New messages open a desktop preview and respect Dux's notification sound and timeout settings.

</td>
<td width="50%" valign="top">

**🗂️ One timeline**<br />
See messages from all Gotify applications, newest first. Load older messages when you need them.

</td>
</tr>
<tr>
<td valign="top">

**🎨 Native panel settings**<br />
Place the center on the left or right and choose the default Dux backdrop or a transparent one.

</td>
<td valign="top">

**📝 Markdown messages**<br />
Read formatted reports and open dashboard links or message buttons in your default browser.

</td>
</tr>
<tr>
<td valign="top">

**🗑️ Message management**<br />
Delete a single message or use **Clear all** to delete your Gotify history after confirmation.

</td>
<td valign="top">

**🔑 Connection checks**<br />
**Apply** verifies the Gotify API and live stream before saving credentials. **Revoke** disconnects this profile without revoking the token on the server.

</td>
</tr>
</table>

## 📦 Install

> [!IMPORTANT]
> dux-gotify-plugin requires **Dux Shell 2.1.2 or newer** and the **Qt WebSockets** QML module (`qt6-websockets` on Arch Linux).

### Option 1: Dux Settings (recommended)

1. Open **Dux Settings → Plugins**.
2. Select **Browse** and search for **Gotify**.
3. Select **Install**, then restart Dux Shell.

```bash
dms restart
```

### Option 2: CLI

```bash
dms plugins install gotify
dms restart
```

## ⚙️ Configure

In **Dux Settings → Plugins → Gotify**, enter the **Gotify server URL** and a **client token** from Gotify's **Clients** page, then select **Apply**. Use the final HTTPS URL, including any deployment subpath. **Apply** tests both the API and the WebSocket before saving. If the test fails, the form shows what to check and keeps your draft for another attempt. Successful setup starts live notifications without restarting Dux Shell. HTTP is supported for local testing but does not protect credentials or messages in transit.

Set **Notification center position** to **Right** (the default) or **Left** in the Gotify plugin settings. It applies immediately without reconnecting and does not change Dux's global popup position. The center uses 25% of the monitor's width, or 15% on monitors with a 21:9 aspect ratio or wider.

Set **Notification center background** to **Dux default** (the default) or **Transparent**. Transparent removes the panel backdrop without fading card surfaces or text. Dux's **Connected** surface effect uses a shared background and takes precedence. Revoking credentials does not reset either display preference.

## 🔔 Use

To open or close the notification center, run:

```bash
dms ipc call gotify toggle
```

This opens the center on the focused monitor or closes it if it is already open. It does not disable the plugin or require a bar widget.

- A live message opens a preview or returns the open center to the newest message. The new card slides in from above and gets a brief green border and a lighter background. With reduced motion or animations turned off, the highlight stays static. Live messages also play the Dux notification sound, subject to the shell's sound and mute settings. The center closes after the Dux normal notification timeout if left unattended, whether opened automatically or by shortcut (five seconds if the Dux timeout is disabled). Moving the pointer over the center cancels the timeout. Move it away or press the shortcut again to close.
- The center shows messages from **all applications**, newest first. Hover over any card to highlight it.
- Message timestamps follow Dux's regional settings and bar date and time formats, with a four-digit year.
- Select **Load older messages** for more history. The trash icon deletes one message. After Gotify confirms the deletion, the card slides out toward the panel's screen edge, or disappears immediately with reduced motion. **Clear all** deletes all messages from the server after confirmation.
- HTTP and HTTPS links in Markdown messages and Gotify message buttons open in your default browser. Buttons use the destination URL only; the plugin does not send the action's HTTP method, headers, or body.
- Application icons refresh when the center opens or reconnects.

### ⌨️ Set a keyboard shortcut

In **Dux Settings → Input → Keyboard shortcuts**, assign a key combination to the following command:

```bash
dms ipc call gotify toggle
```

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
