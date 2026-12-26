#!/bin/bash
# Installs or updates AeroSpace Cmd-Tab in /Applications and starts it.
#   curl -fsSL https://raw.githubusercontent.com/hmbakhsh/aerospace-cmd-tab/main/install.sh | bash
#   ... | VERSION=1.0 bash     a specific version
main() {
  set -euo pipefail
  local name="AeroSpace Cmd-Tab" base="https://github.com/hmbakhsh/aerospace-cmd-tab/releases" zip="AeroSpace-Cmd-Tab.zip"
  local app="/Applications/$name.app" url tmp
  [[ "$(uname)" == Darwin && "$(sw_vers -productVersion | cut -d. -f1)" -ge 14 ]] || { echo "Needs macOS 14 or later."; exit 1; }
  if [[ -d /opt/homebrew/Caskroom/aerospace-cmd-tab || -d /usr/local/Caskroom/aerospace-cmd-tab ]]; then
    echo "Installed with Homebrew. Update with: brew update && brew upgrade --cask aerospace-cmd-tab"; exit 1
  fi
  url="$base/latest/download/$zip"
  [[ -z "${VERSION:-}" ]] || url="$base/download/v$VERSION/$zip"
  tmp="$(mktemp -d)"
  echo "Downloading ${VERSION:-the latest version}..."
  curl -fsSL "$url" -o "$tmp/app.zip"
  ditto -x -k "$tmp/app.zip" "$tmp"
  launchctl bootout "gui/$(id -u)/com.hbak.aerospace-cmd-tab" 2>/dev/null || true
  [[ ! -e "$app" ]] || mv "$app" "$tmp/old.app"
  ditto "$tmp/$name.app" "$app"
  open "$app"
  echo "Installed $("$app/Contents/MacOS/aerospace-cmd-tab" --version). Allow it in System Settings when macOS asks."
}
main
