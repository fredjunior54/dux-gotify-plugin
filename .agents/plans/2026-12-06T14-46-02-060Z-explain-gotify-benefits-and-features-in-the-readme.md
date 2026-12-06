# Explain Gotify benefits and features in the README

## Goal and assumptions

Add **Why dux-gotify-plugin** and **Features** sections in the supplied style, place relevant badges immediately under the version, and reduce keyboard shortcut guidance to the native Dux Settings path and command. Include the owner's existing uncommitted README edits in the same documentation commit, keeping their shorter structure and correcting factual conflicts.

## Findings

- `README.md` is the only modified tracked file. The owner's draft replaces the manual install instructions with a short CLI install flow and streamlines configuration. Preserve that approach. The draft's `2.0` minimum and `dux-gotify-plugin` install ID conflict with `plugin.json` and `plugins/gotify.json`, which declare `>=2.1.2` and `gotify`. The installed Dux CLI installs by registry ID and its configured official registry browse did not list Gotify. The repository already provides its own registry descriptor.
- `GotifyDaemon.qml` and `GotifyCenter.qml` implement a single live connection, a combined timeline backed by Gotify, older history on demand, visual accents for live arrivals, the shell notification sound, Markdown support, and deletion controls. `GotifySettings.qml` supplies credential validation and independent placement and background preferences.
- GitHub has the `v0.1.9` tag, `LICENSE` is MIT, and `plugin.json` supplies the minimum Dux version. The repository has no tracked CI or security workflows to badge. Installed Dux 2.1.2 has a shortcut editor with a command field (`KeybindsTab.qml` and `KeybindEditorDialog.qml`).

## Implementation

1. Add linked **Version**, **Dux Shell**, and **MIT License** badges below the existing version line without changing its format. Use the latest Git tag (not GitHub Releases) for Version and use `plugin.json` for the dynamic Dux requirement. Link to tags, the README install section, and `LICENSE`, respectively. Do not add badges for metrics, workflows, or releases not maintained by the project.
2. After the intro and screenshot, add `## ✨ Why dux-gotify-plugin` with a short explanation of opening Gotify notifications in Dux without a browser, polling, or a separate service. Follow it with `## 🚀 Features` and a two-column HTML table modeled on the example: live previews, one timeline, native panel settings, Markdown, notification management, and tested connection setup. Use concise American English and claim only implemented behavior.
3. Keep the owner's short install flow, but show the declared Dux 2.1.2 minimum and Qt WebSockets dependency and register the repository before running `dms plugins install gotify` while the plugin is not in the official registry. Once the official registry lists it under the same `gotify` ID, the install command works without registering the repository first. Keep the owner's configuration edits. Under `### ⌨️ Set a keyboard shortcut`, say `In **Dux Settings → Input → Keyboard shortcuts**, assign a key combination to the following command:` and put `dms ipc call gotify toggle` on its own in a fenced `bash` code block. Remove compositor-specific instructions and do not add alternatives.
4. Stage the reviewed README changes (including the owner's draft edits), run the existing bump script once with a documentation commit subject, and atomically push `main` and the new version tag. Do not change runtime code or submit the plugin to an external registry.

## Verification

- Confirm the table has two cells per row, the screenshot and relative links resolve, and the shortcut subsection contains only the requested instructions. Check badge targets, the minimum Dux version and install ID against the descriptors, and `git diff --check`.
- Where available, verify registry lookup and CLI installation in an isolated Dux profile, not the live profile. Check that the tag resolves to the commit with matching README and manifest versions and that the push leaves a clean worktree.

## Risks and trade-offs

- A Git tag badge reflects the newest published tag and can lag briefly because of Shields caching. Keep the explicit version line as the local source for readers of a checkout.
- The Dux compatibility statement follows the manifest rather than promising support for an older version. The shortcut section stays compositor-neutral without making claims about which compositor backends implement the editor.
