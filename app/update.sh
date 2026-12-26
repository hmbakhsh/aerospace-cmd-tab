#!/bin/bash
# Updates the app at $1 the way it was installed (Homebrew or zip), then starts
# the new version. Run by the app; output goes to its log.
main() {
  set -euo pipefail
  local app="$1" repo="hmbakhsh/aerospace-cmd-tab" cask="aerospace-cmd-tab" zip="AeroSpace-Cmd-Tab.zip"
  local brew="" before after p
  before="$("$app/Contents/MacOS/aerospace-cmd-tab" --version)"
  for p in /opt/homebrew /usr/local; do
    [[ -d "$p/Caskroom/$cask" && -x "$p/bin/brew" ]] && brew="$p/bin/brew"
  done
  if [[ -n "$brew" ]]; then
    "$brew" update --quiet
    "$brew" upgrade --cask "hmbakhsh/tap/$cask"
  else
    tmp="$(mktemp -d)"
    curl -fsSL "https://github.com/$repo/releases/latest/download/$zip" -o "$tmp/app.zip"
    ditto -x -k "$tmp/app.zip" "$tmp"
    # Only accept a build signed by whoever signed this one.
    local req
    req="$(codesign -d -r- "$app" 2>/dev/null | sed -n 's/^.*designated => //p')"
    codesign --verify --deep --strict -R="$req" "$tmp/$(basename "$app")"
    mv "$app" "$tmp/old.app"
    ditto "$tmp/$(basename "$app")" "$app" || { mv "$app" "$tmp/failed.app"; mv "$tmp/old.app" "$app"; exit 1; }
  fi
  after="$("$app/Contents/MacOS/aerospace-cmd-tab" --version)"
  [[ "$before" == "$after" ]] && { echo "still on $after"; return; }
  echo "updated $before -> $after"
  launchctl kickstart -k "gui/$(id -u)/com.hbak.aerospace-cmd-tab" || open "$app"
}
main "$@"
exit
