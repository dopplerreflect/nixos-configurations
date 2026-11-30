#!/usr/bin/env bash
# Report when a newer freebuff-desktop-v* tag exists than the version pinned in
# packages/freebuff-desktop-appimage.nix.
#
# GitHub's releases page and releases.atom bury those pre-releases under the
# CLI's hundreds of releases, but the tag list is complete, so read that.
#
# Usage: freebuff-desktop-update-check [current-version]
#        (without an argument the version is read from this checkout)

set -euo pipefail

repo_url="${REPO_URL:-https://github.com/CodebuffAI/codebuff-community}"

current="${1:-}"
if [[ -z "$current" ]]; then
  here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
  current="$(sed -n 's/^[[:space:]]*version = "\([^"]*\)";$/\1/p' \
    "$here/../packages/freebuff-desktop-appimage.nix")"
fi
if [[ -z "$current" ]]; then
  echo "usage: $0 <current-version>" >&2
  exit 2
fi

newest="$(
  git ls-remote --tags --refs "$repo_url" 'freebuff-desktop-v*' |
    awk -F/ '{ print $NF }' |
    sed 's/^freebuff-desktop-v//' |
    sort -V |
    tail -n 1
)"

if [[ -z "$newest" ]]; then
  echo "could not find any freebuff-desktop-v* tags" >&2
  exit 1
fi

# sort -V, not plain sort: 0.0.99 sorts above 0.0.206 with a plain sort.
if [[ "$newest" == "$current" ]] ||
  [[ "$(printf '%s\n%s\n' "$current" "$newest" | sort -V | tail -n 1)" == "$current" ]]; then
  echo "freebuff-desktop is up to date ($current)"
  exit 0
fi

echo "freebuff-desktop $newest is available (installed: $current)"

# Only notify once per version; the timer runs daily until the pin is bumped.
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/freebuff-desktop-update-check"
if [[ -f "$state_dir/last-notified" ]] &&
  [[ "$(<"$state_dir/last-notified")" == "$newest" ]]; then
  echo "already notified about $newest"
  exit 0
fi

if [[ "${NOTIFY:-1}" != 0 ]]; then
  notify-send --app-name=freebuff-desktop-update \
    "Freebuff Desktop $newest is available" \
    "Installed: $current. Bump packages/freebuff-desktop-appimage.nix."
fi

mkdir -p "$state_dir"
printf '%s\n' "$newest" >"$state_dir/last-notified"
