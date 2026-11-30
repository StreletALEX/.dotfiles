# =====================================================================
# WinApps - One-command installer for Windows apps via winget
# Usage:
#   irm https://raw.githubusercontent.com/StreletALEX/.dotfiles/WinApps/WinApps/Install-WinApps.ps1 | iex
#   or:  powershell -ExecutionPolicy Bypass -File .\Install-WinApps.ps1
# =====================================================================
param(
    [switch]$DryRun,
    [switch]$SkipInstalled
)
$ErrorActionPreference = 'Continue'

function Test-Installed {
    param([string]$Id)
    try {
        $out = winget list --id $Id --source winget 2>$null
        return ($out -match [regex]::Escape($Id))
    } catch { return $false }
}

function Install-App {
    param([string]$Id, [string]$Name)
    Write-Host ""
    Write-Host "[*] $Name ($Id)" -ForegroundColor Cyan
    if ($SkipInstalled -and (Test-Installed $Id)) {
        Write-Host "[=] Already installed, skipping." -ForegroundColor Yellow
        return
    }
    if ($DryRun) {
        Write-Host "[dry-run] winget install -e --id $Id --source winget" -ForegroundColor DarkGray
        return
    }
    winget install -e --id $Id --source winget --accept-package-agreements --accept-source-agreements --silent
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[+] Installed $Name" -ForegroundColor Green
    } else {
        Write-Host "[!] Failed $Name (exit $LASTEXITCODE)" -ForegroundColor Red
    }
}

Write-Host "=== WinApps installer (winget) ===" -ForegroundColor Cyan
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Host "[!] winget not found. Install 'App Installer' from Microsoft Store first." -ForegroundColor Red
    return
}

# --- Apps available on winget ---
Install-App -Id 'BlueStack.BlueStacks'            -Name 'BlueStacks'
Install-App -Id 'Brave.Brave'                     -Name 'Brave Browser'
Install-App -Id 'Discord.Discord'                  -Name 'Discord'
Install-App -Id 'Docker.DockerDesktop'            -Name 'Docker Desktop'
Install-App -Id 'EpicGames.EpicGamesLauncher'     -Name 'Epic Games Launcher'
Install-App -Id 'voidtools.Everything'            -Name 'Everything'
Install-App -Id 'FACEITLTD.FACEITClient'          -Name 'FACEIT'
Install-App -Id 'Mozilla.Firefox'                 -Name 'Firefox'
Install-App -Id 'Git.Git'                         -Name 'Git'
Install-App -Id 'GOG.Galaxy'                      -Name 'GOG Galaxy'
Install-App -Id 'Oracle.JavaRuntimeEnvironment'   -Name 'Java 8 Runtime'
Install-App -Id 'Logitech.GHUB'                   -Name 'Logitech G HUB'
Install-App -Id 'Modrinth.ModrinthApp'            -Name 'Modrinth App'
Install-App -Id 'OpenJS.NodeJS'                   -Name 'Node.js'
Install-App -Id 'OBSProject.OBSStudio'           -Name 'OBS Studio'
Install-App -Id 'Microsoft.Office'                -Name 'Microsoft Office / Microsoft 365'
Install-App -Id 'Anomaly.OpenCode.Desktop'        -Name 'OpenCode Desktop'
Install-App -Id 'Famatech.RadminVPN'              -Name 'Radmin VPN'
Install-App -Id 'Roblox.Roblox'                   -Name 'Roblox'
Install-App -Id 'Valve.Steam'                     -Name 'Steam'
Install-App -Id 'Microsoft.VisualStudioCode'      -Name 'Visual Studio Code'
Install-App -Id 'RARLab.WinRAR'                   -Name 'WinRAR'

# --- Apps NOT available on winget (install manually) ---
Write-Host ""
Write-Host "=== Manual installs (not on winget) ===" -ForegroundColor Yellow
$manual = @(
    'AMD Software: Adrenalin Edition (AMD installer)',
    'AMD Ryzen Master (AMD installer)',
    'AutoClicker (no winget package)',
    'LegacyLauncher (Minecraft launcher)',
    'Wand (no winget package)'
)
foreach ($m in $manual) { Write-Host "  - $m" -ForegroundColor Yellow }

Write-Host ""
Write-Host "=== Useful tools (optional) ===" -ForegroundColor Cyan
Write-Host "  Mass Grave (activate Windows/Office):  irm https://get.activated.win | iex" -ForegroundColor Yellow
Write-Host "  Chris Titus winutil (tweaks):          irm https://christitus.com/win | iex" -ForegroundColor Yellow
Write-Host ""
Write-Host "=== Done ===" -ForegroundColor Cyan