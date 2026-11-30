# .dotfiles

Saved settings or customization of random things.

# List:

- Discord 2026-10-27
- Windows Terminal Ui 2026-11-25
- Apps 2026-11-30

## Apps (WinApps branch)

One-command installer for the apps in `D:\download` using `winget`:

```powershell
irm https://raw.githubusercontent.com/StreletALEX/.dotfiles/WinApps/WinApps/Install-WinApps.ps1 | iex
```

See the `WinApps` branch for details.

## Useful links

### Mass Grave — Microsoft Activation Scripts
Activates Windows and Office.

- Repo: https://github.com/massgravel/Microsoft-Activation-Scripts
- Run:
  ```powershell
  irm https://get.activated.win | iex
  ```

### Chris Titus Tech — winutil
Windows tweaks, installs and optimizations.

- Repo: https://github.com/ChrisTitusTech/winutil
- Run:
  ```powershell
  irm https://christitus.com/win | iex
  ```