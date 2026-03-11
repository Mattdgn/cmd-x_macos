# CmdX

Cut & paste files in Finder. Finally.

macOS has never supported `Cmd+X` for files. CmdX fixes that — lightweight, native, runs in your menu bar.

## How it works

1. **Cmd+X** in Finder → copies the selected files and enters cut mode
2. **Cmd+V** in Finder → moves the files instead of copying them
3. **Escape** or **Cmd+C** → cancels cut mode

That's it. No config needed.

## Install

### Download

Grab the latest `.dmg` from [Releases](https://github.com/Mattdgn/cmd-x_macos/releases), drag to Applications, done.

### Homebrew

```bash
brew install --cask cmdx
```

### Build from source

```bash
git clone https://github.com/Mattdgn/cmd-x_macos.git
cd cmd-x_macos
bash build.sh
cp -r build/CmdX.app /Applications/
```

## Permissions

On first launch, CmdX will ask for:

- **Input Monitoring** — to detect keyboard shortcuts
- **Automation (Finder)** — to read the current selection and destination folder
- **Files and Folders** — to move files between directories

Each permission is requested once. After granting, CmdX works silently from the menu bar.

## Features

- Menu bar icon with cut mode indicator (scissors rotate when active)
- Sound feedback (toggle on/off)
- Auto-cancel timer (off, 1, 5, 10, or 30 min)
- Launch at Login
- Lightweight — no background CPU usage

## How it works under the hood

CmdX uses a **listen-only** `CGEventTap` to detect `Cmd+X` / `Cmd+V` system-wide (App Store compatible — no Accessibility permission required).

When you press `Cmd+X` in Finder:
1. The selection is read via AppleScript and copied to the clipboard
2. The app enters "cut mode" (scissors icon rotates)

When you press `Cmd+V` in Finder while in cut mode:
1. The clipboard is cleared so Finder's native paste becomes a no-op
2. The destination folder is read via AppleScript
3. Files are moved using `FileManager` (Swift native API)

No files are touched until you paste. Cancel anytime with Escape or Cmd+C.

## License

[MIT](LICENSE)

---

Made by [@mattdgn](https://x.com/mattdgn)
