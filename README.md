# AeroSpace Cmd-Tab

A ⌘Tab window switcher for the [AeroSpace](https://github.com/nikitabobko/AeroSpace) tiling window manager on macOS.

<p align="center">
  <img src="docs/list.webp" width="820" alt="Switcher listing six windows with workspace, app icon and title">
</p>

The macOS switcher lists apps and knows nothing about AeroSpace workspaces. This one lists every window on every workspace, most recently used first. Pick one and AeroSpace takes you to it.

## Install

You need macOS 14 or later and AeroSpace 0.21 or later.

```bash
brew trust --cask hmbakhsh/tap/aerospace-cmd-tab
brew install --cask hmbakhsh/tap/aerospace-cmd-tab
open -a "AeroSpace Cmd-Tab"
```

Without Homebrew:

```bash
curl -fsSL https://raw.githubusercontent.com/hmbakhsh/aerospace-cmd-tab/main/install.sh | bash
```

It starts at login from then on. Allow **AeroSpace Cmd-Tab** in **System Settings → Privacy & Security**. The app needs this to catch ⌘Tab. The section depends on your macOS version:

| macOS | Section |
| --- | --- |
| 14 to 26 | Accessibility |
| 27.0 to 27.2 | Device Control and Data Access |
| 27.3 and later | System & App Protection Override |

Until you allow it, and whenever AeroSpace isn't running, ⌘Tab opens the macOS switcher as usual.

## Keys

| Key | Action |
| --- | --- |
| Hold `⌘`, press `Tab` | Open, then move to the next window |
| `⇧Tab` | Previous window |
| Arrow keys, or the mouse | Move |
| Release `⌘`, `Return`, or click | Switch to the window |
| `Esc` | Cancel |

## Settings

Click the menu bar icon.

- **Style:** List (default) or Previews, which shows a thumbnail of each window
- **Size:** Small, Medium or Large
- **Order:** most recent first, or by workspace
- **Previews per row**, **window titles** and **automatic updates**

Previews need **Screen Recording**. macOS asks when you switch to Previews, and may ask again from time to time. List never needs it. Images stay in memory and are never saved or sent.

To leave workspaces out of the switcher:

```bash
defaults write com.hbak.aerospace-cmd-tab hiddenWorkspaces -array H Z
```

If the `aerospace` command is somewhere unusual, set its path and reopen the app:

```bash
defaults write com.hbak.aerospace-cmd-tab aerospacePath /path/to/aerospace
```

## Update

Automatic, checked every 6 hours. To update now, run `brew update && brew upgrade --cask aerospace-cmd-tab`, or the `curl` line again.

## Uninstall

```bash
brew uninstall --zap --cask aerospace-cmd-tab
```

Without Homebrew, quit it from the menu bar, then delete the app and `~/Library/LaunchAgents/com.hbak.aerospace-cmd-tab.plist`.

## Troubleshooting

- **⌘Tab still opens the macOS switcher:** the menu bar icon shows **Allow ⌘Tab Access…** if the permission is missing. If it's already on in System Settings, turn it off and on again.
- **Previews show app icons:** choose **Allow Screen Recording…** from the menu bar icon. The app restarts itself once you allow it. Windows with nothing to capture always show their icon.
- **Anything else:** open an issue with `~/Library/Logs/aerospace-cmd-tab.log`.

The app is signed with its own certificate and isn't notarized by Apple. It contacts GitHub to check for updates, and nothing else.

## Development

`app/build.sh` builds the app into `dist/`, and `app/build.sh --install` also installs and starts it. Local builds are signed ad hoc, so macOS asks for the permissions again after each one.

`./release.sh 1.1` tags the version, waits for CI to build and publish it, then updates the cask in [hmbakhsh/homebrew-tap](https://github.com/hmbakhsh/homebrew-tap).

An independent project, not affiliated with AeroSpace. [MIT licence](LICENSE).
