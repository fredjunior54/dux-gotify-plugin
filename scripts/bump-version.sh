#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 1 || -z $1 ]]; then
    printf '%s\n' 'Usage: scripts/bump-version.sh "type: describe the change 🔔"' >&2
    exit 1
fi

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

current=$(jq -er '.version | strings' plugin.json)
if [[ ! $current =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
    printf '%s\n' 'Expected a MAJOR.MINOR.PATCH version in plugin.json.' >&2
    exit 1
fi
next="${BASH_REMATCH[1]}.${BASH_REMATCH[2]}.$((BASH_REMATCH[3] + 1))"

tag="v$next"
if git show-ref --verify --quiet "refs/tags/$tag"; then
    printf 'Tag %s already exists.\n' "$tag" >&2
    exit 1
fi
if ! git diff --quiet -- plugin.json README.md; then
    printf '%s\n' 'Review and stage all changes to plugin.json and README.md before bumping.' >&2
    exit 1
fi

manifest_line='^([[:space:]]*"version"[[:space:]]*:[[:space:]]*)"[0-9]+\.[0-9]+\.[0-9]+"([[:space:]]*,?[[:space:]]*)$'
readme_line='^<p align="center"><strong>Version [0-9]+\.[0-9]+\.[0-9]+</strong></p>$'
if [[ $(grep -Ec "$manifest_line" plugin.json) != 1 || $(grep -Ec "$readme_line" README.md) != 1 ]]; then
    printf '%s\n' 'Expected one version line in plugin.json and README.md.' >&2
    exit 1
fi

sed -i -E "s/$manifest_line/\1\"$next\"\2/" plugin.json
sed -i -E "s|$readme_line|<p align=\"center\"><strong>Version $next</strong></p>|" README.md
git add -- plugin.json README.md
git diff --cached --check
git commit -m "$1"
git tag -a "$tag" -m "Version $next"
printf 'Bumped version: %s → %s (tag %s)\n' "$current" "$next" "$tag"
