# WinApps

One PowerShell command installs everything. **Ansible** does the work —
winget is only used for the few apps that have no Chocolatey package.

## Run

From an **elevated** (Administrator) PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\Install-WinApps.ps1
```

or the one-liner (downloads the helper files it needs):

```powershell
irm https://raw.githubusercontent.com/StreletALEX/.dotfiles/WinApps/WinApps/Install-WinApps.ps1 | iex
```

| Flag | Effect |
|---|---|
| `-DryRun` | print the whole plan, install nothing |
| `-SkipAnsible` | skip the Ansible stage (Chocolatey / npm / pipx apps) |
| `-SkipOffice` | skip the Microsoft 365 C2R installer |
| `-SkipWinget` | skip the winget fallback apps |
| `-SkipHotkey` | skip disabling Win+Shift+S |

## How it works

Ansible cannot run on Windows natively, so the script builds the smallest
possible Ansible pipeline around the machine:

1. **WSL + Ubuntu** — installed by the script (`wsl --install`). Ansible's
   controller runs inside Ubuntu. If WSL was not installed before, Windows
   needs one reboot, then run the script again.
2. **WinRM HTTPS listener** — created with Ansible's official
   `ConfigureRemotingForAnsible.ps1` (self-signed cert, port 5986, Basic
   auth) plus the firewall rule for it.
3. **Ansible playbook** — `ansible/run.sh` runs inside WSL, installs
   Ansible + pywinrm (first time only), then executes `ansible/site.yml`
   against Windows over WinRM: all Chocolatey apps, npm globals and pipx.
   You are asked **once** for your Windows password; it is passed to WSL
   through an environment variable (`WSLENV`) and never written to disk.
4. **Microsoft 365** — installed with the C2R **online installer**
   (`O365ProPlusRetail`, x64, en-US) whose link is read live from
   https://massgrave.dev/office_c2r_links (a known-good link is
   hardcoded as fallback, since the link can change). The installer is
   straight from Microsoft's `c2rsetup.officeapps.live.com` servers;
   skipped automatically if any Office is already installed.
5. **winget fallback** — apps that have no Chocolatey package are installed
   by the same command with winget.
6. **Registry tweak** — `Disable-SnippingHotkey.ps1` removes Win+Shift+S.

Every stage is idempotent: re-running only installs what is missing.

## All apps that have an installer

### Installed by Ansible — Chocolatey

| App | Chocolatey package |
|---|---|
| BlueStacks | `bluestacks` |
| Brave Browser | `brave` |
| CrystalDiskInfo | `crystaldiskinfo` |
| Discord | `discord` |
| Docker Desktop | `docker-desktop` |
| EarTrumpet | `eartrumpet` |
| Epic Games Launcher | `epicgameslauncher` |
| Everything | `everything` |
| FACEIT | `faceit` |
| Firefox | `firefox` |
| Git | `git` |
| GOG Galaxy | `gog-galaxy` |
| Java 8 Runtime | `jre8` |
| Logitech G HUB | `lghub` |
| Node.js LTS (ships npm) | `nodejs-lts` |
| OBS Studio | `obs-studio` |
| Python 3 | `python3` |
| qBittorrent | `qbittorrent` |
| QuickLook | `quicklook` |
| Radmin VPN | `radmin-vpn` |
| Steam | `steam` |
| Telegram | `telegram` |
| Visual Studio Code | `vscode` |
| WinRAR | `winrar` |

### Installed by Ansible — npm (needs Node.js above)

| Tool | npm package |
|---|---|
| OpenCode CLI | `opencode-ai` |
| Bun | `bun` |

> OpenCode appears twice on purpose, not duplicated: the **CLI**
> (`opencode-ai`, npm) and the **Desktop app** (winget) are two
> different programs.

### Installed by Ansible — pip (needs Python above)

| Tool | pip package |
|---|---|
| pipx | `pipx` |

Want CLI tools installed through pipx? Add them to
`ansible/vars/apps.yml` → `pipx_packages` and re-run.

### Installed by the same command — Microsoft 365 (massgrave.dev C2R online installer)

| App | Installer |
|---|---|
| Microsoft 365 (O365ProPlusRetail, x64, en-US) | C2R online installer from `c2rsetup.officeapps.live.com`; link read live from https://massgrave.dev/office_c2r_links with a hardcoded fallback |

Any already-installed Office (winget, manual, older C2R) is detected and
this stage is skipped, so Office is never installed twice.

### Installed by the same command — winget fallback (no Chocolatey package exists)

| App | winget id |
|---|---|
| Modrinth App | `Modrinth.ModrinthApp` |
| OpenCode Desktop | `Anomaly.OpenCode.Desktop` |
| Roblox | `Roblox.Roblox` |

### Installed by the script itself — bootstrap

| Component | How |
|---|---|
| Windows Subsystem for Linux + Ubuntu | `wsl --install` (Ansible needs a Linux controller) |
| WinRM HTTPS listener + firewall rule | Ansible's `ConfigureRemotingForAnsible.ps1` |

### Registry tweak — Disable-SnippingHotkey.ps1

| Shortcut | How it is removed |
|---|---|
| Win+Shift+S (Snipping Tool) — and Win+S | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced` → `DisabledHotkeys = "S"` |

Works alone too:

```powershell
.\Disable-SnippingHotkey.ps1 -RestartExplorer   # apply immediately
.\Disable-SnippingHotkey.ps1 -Restore           # bring the shortcut back
```

### Manual — no installer exists anywhere

- AMD Software: Adrenalin Edition (AMD installer from amd.com)
- AMD Ryzen Master (AMD installer from amd.com)
- AutoClicker
- LegacyLauncher (Minecraft)
- Wand

## Where the app lists live

- Chocolatey apps / npm globals / pipx tools → `ansible/vars/apps.yml`
- winget fallback apps → `$wingetApps` at the top of `Install-WinApps.ps1`
- Microsoft 365 C2R link → scraped from massgrave.dev, fallback in `Get-OfficeC2rUrl`
- flat text list of everything → `apps.txt`

## Troubleshooting

- **WSL just got installed and nothing happens** → reboot once, run the
  script again (Windows requires it a single time).
- **First Ubuntu start asks for a username** → that is WSL's normal
  first-run setup; finish it, then re-run the script.
- **Microsoft account** → when the script asks for the WinRM username,
  use `MicrosoftAccount\name@example.com` instead of the local name.
- **A Chocolatey app fails** → package names occasionally change on
  https://community.chocolatey.org — fix the name in `ansible/vars/apps.yml`.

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
