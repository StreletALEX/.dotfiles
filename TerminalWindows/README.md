# TerminalWindows - Windows Terminal / PowerShell UI

## How it looks

![Terminal UI](screenshot.png)

A customized Windows Terminal + PowerShell setup: mountain wallpaper with acrylic blur,
directory icons, and a right-aligned panel showing date & time, RAM usage, local IP and
public IP (each in a different color). Includes a startup system-information banner.

## Contents

- `settings.json` - Windows Terminal settings (background image, opacity, color scheme, font)
- `Microsoft.PowerShell_profile.ps1` - PowerShell profile (oh-my-posh, Terminal-Icons, banner)
- `theme.omp.json` - oh-my-posh theme (right-aligned date/time, RAM, local IP, public IP)
- `wallpaper.jpg` - the background wallpaper (the installer copies it; the web URL is only a fallback)
- `Install-TerminalWP.ps1` - one-click installer
- `screenshot.png` - preview

## Wallpaper folder

The wallpaper is stored in `%USERPROFILE%\TerminalWP\` (folder named `TerminalWP`).

## Install

One command (nothing to download, nothing to enable first):

```powershell
irm https://raw.githubusercontent.com/StreletALEX/.dotfiles/terminalui/TerminalWindows/Install-TerminalWP.ps1 | iex
```

Or from a clone of this repo — use `-ExecutionPolicy Bypass`, because plain
`.\Install-TerminalWP.ps1` fails with "running scripts is disabled" on files
downloaded from the internet (Windows flags them as remote and unsigned):

```powershell
powershell -ExecutionPolicy Bypass -File .\Install-TerminalWP.ps1
```

Options: `-SkipTerminalSettings` (leave Windows Terminal's settings.json alone),
`-WallpaperFolder <path>` (default `%USERPROFILE%\TerminalWP`).

The installer automatically installs, skipping what is already present:

- Windows Terminal, PowerShell 7, oh-my-posh (winget)
- the Nerd Font (CaskaydiaCove, via oh-my-posh)
- Terminal-Icons + PSReadLine modules (PowerShell Gallery)
- the wallpaper -> `%USERPROFILE%\TerminalWP\wallpaper.jpg`
- the theme -> `%USERPROFILE%\.config\oh-my-posh\theme.omp.json`
- the profile for BOTH Windows PowerShell and PowerShell 7
  (your old profile is kept as `Microsoft.PowerShell_profile.ps1.bak`)
- Windows Terminal's `settings.json` — applied with the wallpaper path fixed
  for this machine, so the font, color scheme, wallpaper and acrylic work
  without any manual editing (old settings kept as `settings.json.bak`)

Then restart Windows Terminal. That's it.

> If icons ever look like boxes, the font step did not finish:
> run `oh-my-posh font install CascadiaCode` and restart Terminal.
