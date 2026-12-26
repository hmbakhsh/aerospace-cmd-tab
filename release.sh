#!/bin/bash
# Publishes a version end to end:  ./release.sh 1.1
# Tags it, waits for CI to build and publish it, then updates the Homebrew cask.
set -euo pipefail
V="${1:?usage: ./release.sh <version>}"
REPO="hmbakhsh/aerospace-cmd-tab"
TAP="hmbakhsh/homebrew-tap"
CASK="Casks/aerospace-cmd-tab.rb"

git fetch -q origin main
[[ -z "$(git status --porcelain)" && "$(git rev-parse HEAD)" == "$(git rev-parse origin/main)" ]] ||
  { echo "Commit and push main first."; exit 1; }
git tag "v$V"
git push -q origin "v$V"

echo "Waiting for the release build..."
RUN=""
until [[ -n "$RUN" ]]; do
  sleep 5
  RUN="$(gh run list -R "$REPO" --workflow release.yml --branch "v$V" -L 1 --json databaseId -q '.[0].databaseId')"
done
gh run watch "$RUN" -R "$REPO" --exit-status >/dev/null

TMP="$(mktemp -d)"
gh release download "v$V" -R "$REPO" -p AeroSpace-Cmd-Tab.zip -D "$TMP"
SHA="$(shasum -a 256 "$TMP/AeroSpace-Cmd-Tab.zip" | cut -d' ' -f1)"
sed -e "s/__VERSION__/$V/" -e "s/__SHA256__/$SHA/" cask.rb >"$TMP/cask.rb"
ARGS=(-f message="aerospace-cmd-tab $V" -f content="$(base64 <"$TMP/cask.rb")")
OLD="$(gh api "repos/$TAP/contents/$CASK" -q .sha 2>/dev/null)" && ARGS+=(-f sha="$OLD")
gh api -X PUT "repos/$TAP/contents/$CASK" "${ARGS[@]}" >/dev/null
echo "Released $V"
