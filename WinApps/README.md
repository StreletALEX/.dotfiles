# WinApps

One-command installer for the apps in `D:\download`, using `winget`.

## Run

```powershell
irm https://raw.githubusercontent.com/StreletALEX/.dotfiles/WinApps/WinApps/Install-WinApps.ps1 | iex
```

Or locally:

```powershell
powershell -ExecutionPolicy Bypass -File .\Install-WinApps.ps1
```

Dry run (list only, no install):

```powershell
.\Install-WinApps.ps1 -DryRun
```

## Notes
- Requires `winget` (App Installer) from the Microsoft Store.
- Apps not available on winget (AMD Software, AMD Ryzen Master, AutoClicker, LegacyLauncher, Wand) are listed at the end for manual install.