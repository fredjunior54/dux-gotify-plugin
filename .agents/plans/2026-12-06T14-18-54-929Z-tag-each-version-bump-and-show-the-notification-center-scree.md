# Tag each version bump and show the notification center screenshot

## Goal and assumptions

Create a Git tag automatically on each committed patch bump, and show the supplied notification center screenshot in the README. Use `vMAJOR.MINOR.PATCH` tags, starting with the next patch. Do not backfill old tags or create GitHub Releases.

## Findings

- `scripts/bump-version.sh` currently increments the patch in `plugin.json` and syncs `README.md`; the caller commits and pushes afterward. A tag created before the commit would point to the previous version.
- `AGENTS.md` requires reviewing and explicitly staging the iteration files, a Conventional Commit subject with an emoji, and publishing to the project remote. No existing tags were found locally or on `origin`.
- `assets/screenshots/screenshot-central.jpg` is the supplied untracked image (480 × 1101, 421 KiB). It shows the notification center and no visible credentials.

## Implementation

1. Embed `assets/screenshots/screenshot-central.jpg` after the README introduction and before **Install**, with an English alt text. Keep the relative path and original image; stage only this screenshot from its directory.
2. Update `scripts/bump-version.sh` to accept one commit subject as its argument. The caller still reviews and explicitly stages the intended changes first. Keep the current patch calculation and version-line checks; reject a duplicate local tag or unstaged changes to the two versioned files before rewriting them. Stage only the generated version updates in `plugin.json` and `README.md`, check the staged diff, and commit with the supplied subject. Create an annotated `v<version>` tag on the resulting commit only after `git commit` succeeds. Keep the script local-only; it must not push or stage unrelated files.
3. Update `AGENTS.md` to describe the revised order: review and stage, run the script once with the commit subject, then publish the branch and the specific version tag together using `git push --atomic`. Do not use `--tags`, force, or retag existing versions. Use the new workflow for this iteration (`0.1.9`, `v0.1.9`).

## Verification

- Run `bash -n scripts/bump-version.sh` and `git diff --check`. Verify the README image path resolves and only the intended asset is staged.
- Exercise the script in a disposable Git repository: verify matching versions, the annotated tag dereferencing to the new commit, unrelated unstaged changes staying unstaged, duplicate tag rejection without changing versions, and failed commit creating no tag.
- Review and stage only the intended real changes, run the bump script once, and verify the tag dereferences to the commit containing version `0.1.9` and the screenshot. Push the branch and that tag atomically to `origin`; confirm the published refs and clean worktree.

## Risks and trade-offs

- The script now commits the staging area, so callers must review it before running the bump. Unstaged changes in the versioned files are rejected to avoid including them silently.
- A failed commit stops before tagging and leaves the staged bump for inspection. Atomic push avoids publishing only one of the branch or tag. Report and stop if remote publication fails.
