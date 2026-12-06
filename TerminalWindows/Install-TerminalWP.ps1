# =====================================================================
# TerminalWP - one command installs the whole Windows Terminal UI.
#
# One-liner (nothing to download, no execution policy to fight with):
#   irm https://raw.githubusercontent.com/StreletALEX/.dotfiles/terminalui/TerminalWindows/Install-TerminalWP.ps1 | iex
#
# Or from a clone of the repo ('Bypass' avoids the "running scripts is
# disabled" error that Windows shows for files downloaded from the web):
#   powershell -ExecutionPolicy Bypass -File .\Install-TerminalWP.ps1
#
# Installs, skipping whatever is already present:
#   Windows Terminal, PowerShell 7, oh-my-posh   (winget)
#   CaskaydiaCove Nerd Font                      (oh-my-posh font install)
#   Terminal-Icons + PSReadLine modules          (PowerShell Gallery)
#   wallpaper.jpg      -> %USERPROFILE%\TerminalWP
#   theme.omp.json     -> %USERPROFILE%\.config\oh-my-posh
#   profile            -> Windows PowerShell AND PowerShell 7
#   Windows Terminal settings.json - applied with the wallpaper path of
#     THIS machine, so font/scheme/wallpaper/acrylic need no manual edits.
#
# Options:
#   -WallpaperFolder <path>   where the wallpaper goes (default: %USERPROFILE%\TerminalWP)
#   -SkipTerminalSettings     do not touch Windows Terminal settings.json
# =====================================================================
param(
    [string]$WallpaperFolder = "$env:USERPROFILE\TerminalWP",
    [switch]$SkipTerminalSettings
)
$ErrorActionPreference = 'Continue'
$repoRaw = 'https://raw.githubusercontent.com/StreletALEX/.dotfiles/terminalui/TerminalWindows'

# Windows PowerShell 5.1 defaults to old TLS -> PowerShell Gallery downloads
# fail with "Unable to resolve package source" unless TLS 1.2 is on.
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

function Write-Step { param([string]$m) Write-Host "`n=== $m ===" -ForegroundColor Cyan }
function Write-Ok   { param([string]$m) Write-Host "[+] $m" -ForegroundColor Green }
function Write-Same { param([string]$m) Write-Host "[=] $m" -ForegroundColor Yellow }

# The profile / theme / settings live in the repo NEXT TO this script.
# With `irm | iex` there is no folder - download them once instead.
function Get-Asset {
    param([Parameter(Mandatory = $true)][string]$Name)
    if ($PSScriptRoot) {
        $local = Join-Path $PSScriptRoot $Name
        if (Test-Path $local) { return $local }
    }
    $dest = Join-Path ([IO.Path]::GetTempPath()) "TerminalWP-$Name"
    Invoke-WebRequest -Uri "$repoRaw/$Name" -OutFile $dest -UseBasicParsing
    return $dest
}

# winget changes PATH only for FUTURE processes - pull it in for this one.
function Refresh-Path {
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' +
                [Environment]::GetEnvironmentVariable('Path', 'User')
}

# Right after `winget install`, `oh-my-posh` is often not on PATH yet.
# Find it on disk too, so the font install below actually works.
function Get-OhMyPosh {
    $c = Get-Command oh-my-posh -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    Refresh-Path
    $c = Get-Command oh-my-posh -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    $guess = "$env:LOCALAPPDATA\Programs\oh-my-posh\bin\oh-my-posh.exe"
    if (Test-Path $guess) { return $guess }
    return $null
}

# ---------------------------------------------------------------------
# Prerequisites via winget
# ---------------------------------------------------------------------
Write-Step 'Prerequisites (winget)'

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Host "[!] winget not found - install 'App Installer' from the Microsoft Store, then re-run." -ForegroundColor Red
    return
}

if (Get-Command wt -ErrorAction SilentlyContinue) { Write-Same 'Windows Terminal present.' }
else {
    Write-Host '[*] Installing Windows Terminal...'
    winget install --id Microsoft.WindowsTerminal -e --source winget --accept-package-agreements --accept-source-agreements --silent
    Refresh-Path
}

if (Get-Command pwsh -ErrorAction SilentlyContinue) { Write-Same 'PowerShell 7 present.' }
else {
    Write-Host '[*] Installing PowerShell 7...'
    winget install --id Microsoft.PowerShell -e --source winget --accept-package-agreements --accept-source-agreements --silent
    Refresh-Path
}

if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) { Write-Same 'oh-my-posh present.' }
else {
    Write-Host '[*] Installing oh-my-posh...'
    winget install --id JanDeDobbeleer.OhMyPosh -e --source winget --accept-package-agreements --accept-source-agreements --silent
    Refresh-Path
}

# ---------------------------------------------------------------------
# Nerd Font (CaskaydiaCove) - needed so the theme icons are not boxes
# ---------------------------------------------------------------------
Write-Step 'Nerd Font (CaskaydiaCove)'

$omp = Get-OhMyPosh
if (-not $omp) {
    Write-Host '[!] oh-my-posh not found yet (just installed needs a new window) - font skipped. Re-run the script after restarting the terminal.' -ForegroundColor Red
} else {
    Write-Host '[*] Installing font (downloads from the nerd-fonts release)...'
    try {
        & $omp font install CascadiaCode
        Write-Ok 'Font installed.'
    } catch {
        Write-Host "[!] Font install failed - run manually: oh-my-posh font install CascadiaCode" -ForegroundColor Red
    }
}

# ---------------------------------------------------------------------
# Wallpaper
# ---------------------------------------------------------------------
Write-Step 'Wallpaper'

if (-not (Test-Path $WallpaperFolder)) {
    New-Item -ItemType Directory -Path $WallpaperFolder -Force | Out-Null
    Write-Ok "Created wallpaper folder: $WallpaperFolder"
} else {
    Write-Same "Wallpaper folder exists: $WallpaperFolder"
}

# ---------------------------------------------------------------------
# Wallpaper - ships in the repo, the web URL is only a fallback
# ---------------------------------------------------------------------
$wpFile = Join-Path $WallpaperFolder 'wallpaper.jpg'
if (Test-Path $wpFile) {
    Write-Same 'Wallpaper already present.'
} else {
    Write-Host '[*] Copying wallpaper from the repo...'
    try {
        Copy-Item (Get-Asset 'wallpaper.jpg') $wpFile -Force
        Write-Ok "Wallpaper saved: $wpFile"
    } catch {
        Write-Host '[*] Repo copy unreachable - downloading from the web instead...'
        try {
            Invoke-WebRequest -Uri 'https://images.unsplash.com/photo-1477346611705-65d1883cee1e?q=80&w=1170&auto=format&fit=crop' -OutFile $wpFile -UseBasicParsing
            Write-Ok "Wallpaper downloaded: $wpFile"
        } catch {
            Write-Host "[!] Could not get the wallpaper: $_" -ForegroundColor Red
        }
    }
}

# ---------------------------------------------------------------------
# PowerShell Gallery modules
# ---------------------------------------------------------------------
Write-Step 'PowerShell modules (Terminal-Icons, PSReadLine)'

try {
    if (-not (Get-PackageProvider -Name NuGet -ErrorAction SilentlyContinue)) {
        Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser | Out-Null
    }
    if (-not (Get-Module -ListAvailable Terminal-Icons)) {
        Install-Module Terminal-Icons -Scope CurrentUser -Force -AllowClobber
    } else { Write-Same 'Terminal-Icons present.' }

    if (-not (Get-Module -ListAvailable PSReadLine)) {
        Install-Module PSReadLine -Scope CurrentUser -Force -AllowClobber
    } else { Write-Same 'PSReadLine present.' }
    Write-Ok 'Modules ready.'
} catch {
    Write-Host "[!] Module install issue: $_" -ForegroundColor Red
}

# ---------------------------------------------------------------------
# oh-my-posh theme
# ---------------------------------------------------------------------
Write-Step 'oh-my-posh theme'

$themeDir = Join-Path $env:USERPROFILE '.config\oh-my-posh'
New-Item -ItemType Directory -Path $themeDir -Force | Out-Null
Copy-Item (Get-Asset 'theme.omp.json') (Join-Path $themeDir 'theme.omp.json') -Force
Write-Ok "Theme written: $themeDir\theme.omp.json"

# ---------------------------------------------------------------------
# PowerShell profile - Windows PowerShell AND PowerShell 7
# ---------------------------------------------------------------------
Write-Step 'PowerShell profile (both shells)'

# GetFolderPath follows OneDrive folder redirection too - hardcoding
# "$env:USERPROFILE\Documents" would break on OneDrive machines.
$docs = [Environment]::GetFolderPath('MyDocuments')
$profileSource = Get-Asset 'Microsoft.PowerShell_profile.ps1'
$profilePaths = @(
    (Join-Path $docs 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1'),
    (Join-Path $docs 'PowerShell\Microsoft.PowerShell_profile.ps1')
)
foreach ($pp in $profilePaths) {
    $d = Split-Path $pp
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
    if (Test-Path $pp) {
        Copy-Item $pp "$pp.bak" -Force
        Write-Host "[+] Backed up old profile -> $pp.bak" -ForegroundColor Green
    }
    Copy-Item $profileSource $pp -Force
    Write-Host "[+] Profile written: $pp" -ForegroundColor Green
}

# ---------------------------------------------------------------------
# Windows Terminal settings.json - actually APPLIED, with this machine's
# wallpaper path fixed in (the repo file has the author's machine path)
# ---------------------------------------------------------------------
Write-Step 'Windows Terminal settings'

if ($SkipTerminalSettings) {
    Write-Same 'Skipped (-SkipTerminalSettings).'
} else {
    $wtState    = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState"
    $wtSettings = Join-Path $wtState 'settings.json'
    New-Item -ItemType Directory -Path $wtState -Force | Out-Null

    if (Test-Path $wtSettings) {
        Copy-Item $wtSettings "$wtSettings.bak" -Force
        Write-Host '[+] Backed up existing settings -> settings.json.bak' -ForegroundColor Green
    }

    $settings = Get-Content (Get-Asset 'settings.json') -Raw | ConvertFrom-Json
    $settings.profiles.defaults.backgroundImage = (Join-Path $WallpaperFolder 'wallpaper.jpg')
    $json = $settings | ConvertTo-Json -Depth 100
    # UTF-8 without BOM - some JSON parsers choke on a BOM
    [IO.File]::WriteAllText($wtSettings, $json, (New-Object Text.UTF8Encoding($false)))
    Write-Ok 'settings.json applied - wallpaper/font/scheme/acrylic set for this machine.'
}

# ---------------------------------------------------------------------
# Done
# ---------------------------------------------------------------------
Write-Host "`n=== Done ===" -ForegroundColor Cyan
Write-Host 'Restart Windows Terminal (or open a new window) - everything applies on its own:'
Write-Host '  - wallpaper + acrylic opacity + TerminalWP color scheme + CaskaydiaCove Nerd Font'
Write-Host '  - oh-my-posh prompt, icons, and the system-info banner'
if (-not $SkipTerminalSettings) { Write-Host '  (your previous settings.json is kept at settings.json.bak)' -ForegroundColor DarkGray }
Write-Host 'If icons ever look like boxes, the font step failed - run:  oh-my-posh font install CascadiaCode'
