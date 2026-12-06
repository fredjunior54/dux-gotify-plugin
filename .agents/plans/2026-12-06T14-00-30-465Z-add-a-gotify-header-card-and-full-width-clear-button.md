# Add a Gotify header card and full-width clear button

## Goal and assumptions

Make the notification center header legible and visually identical under **Dux default** and **Transparent**. Present the Gotify logo and name on a compact, non-interactive card with a separate close button. Below it, make **Clear all** a full-width action with the same trash glyph as the per-message buttons. Keep the action neutral; the confirmation remains the destructive step.

## Findings

- `GotifyDaemon.qml` sets `DSlideout.title` to `Gotify`, configures backdrop and placement, and already routes `GotifyCenter.closeRequested` to `panel.hide()`.
- Installed Dux 2.1.2 `Widgets/DSlideout.qml` has no header component or title icon property. Leaving `title` empty hides its built-in header, including its close button, and gives the content the standard top inset.
- `assets/gotify.svg` is already used in `GotifySettings.qml`. `GotifyCenter.qml` uses `Theme.cardSurface` and `Theme.outlineVariant` for message cards, `DActionButton.iconName: "delete"` for individual deletion, and `confirm("/message", text)` for the existing **Clear all** action. Native `DButton` supports `iconName` and a neutral (non-danger) `tonal` variant.

## Implementation

1. Remove the built-in `title` assignment in `GotifyDaemon.qml`. In `GotifyCenter.qml`, add a fixed card-style header above both the timeline and the confirmation content: use existing card surface, border, corner, and spacing tokens without conditioning the styling on the panel background. Place the bundled SVG next to `Gotify`, and a native `DActionButton` with `iconName: "close"` and accessible name `Close` at the trailing edge. Connect it to `closeRequested`; the card itself should not accept clicks or keyboard focus.
2. Change the existing **Clear all** to a full-width native tonal `DButton` with `iconName: "delete"`, aligned to the same content edges as the header and timeline. Keep its existing enabled-state conditions and confirmation handler. Leave the individual trash buttons and notification cards untouched.
3. Leave the slideout backdrop, placement, timeout, arrival accents, and Gotify requests unchanged. Load the README style skill before running `./scripts/bump-version.sh` once to sync the patch version in `plugin.json` and `README.md`. Review and stage only intended files; commit and push using the repository conventions.

## Verification

- Run `qmllint` with the Dux and Quickshell import paths, check version sync, and run `git diff --check`.
- Reload with `dms ipc call plugins reload gotify` in an isolated Dux profile. Check both backdrop modes and both slideout sides: one title, a sharp logo next to it, consistent header styling, and a full-width **Clear all** button with the same glyph as the card trash. Check that only the body scrolls.
- Check the new close button in the timeline and confirmation views, keyboard navigation and Escape, IPC toggle, hover hold and pointer-exit dismissal, and live-only accents under normal and reduced motion. With a disposable Gotify client and application, verify **Clear all** opens confirmation, cancel is a no-op, confirm deletes, and the button remains disabled while disconnected or deleting.

## Verification results

- In an isolated Dux 2.1.2/Niri profile, reloaded the plugin and captured Dux default on the right and Transparent on the left. Both showed the same card styling and full-width action. A scroll test confirmed that the header and action stayed fixed while the timeline moved.
- With disposable Gotify data, verified the disconnected button state, cancel and Escape without deletion, tab navigation inside confirmation, the close button in both views, confirmed deletion, IPC toggle, hover hold, pointer-exit dismissal, and live accents with and without reduced motion. Reopening history did not replay the accent. The existing deletion guard was retained; the brief in-flight disabled state was not captured.
- `qmllint` reported no warnings with the installed Dux and Quickshell imports.

## Risks and trade-offs

- Hiding the native header also hides its close button, so the replacement must stay visible during confirmation and use the existing close path.
- A clickable title would imply an action that is not needed. A transparent text button would not solve contrast over the desktop; a strong destructive color would compete with the header and the existing confirmation.
