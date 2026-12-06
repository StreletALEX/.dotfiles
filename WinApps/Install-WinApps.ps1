# =====================================================================
# WinApps - one command installs every Windows app, driven by ANSIBLE.
#
# Ansible cannot run on Windows natively, so this script builds the
# pipeline around it:
#   1. WSL + Ubuntu            (Ansible's Linux controller lives there)
#   2. WinRM HTTPS listener    (Ansible's way into Windows)
#   3. Ansible playbook        (Chocolatey apps + npm + pipx, see ansible/)
#   4. Microsoft 365           (C2R online installer from massgrave.dev link list)
#   5. winget fallback         (only for apps with no Chocolatey package)
#   6. Win+Shift+S hotkey off  (registry, same trick as for Win+S)
#
# Usage (elevated PowerShell):
#   powershell -ExecutionPolicy Bypass -File .\Install-WinApps.ps1
# One-liner:
#   irm https://raw.githubusercontent.com/StreletALEX/.dotfiles/WinApps/WinApps/Install-WinApps.ps1 | iex
#
# Options:
#   -DryRun       show the plan, install nothing (no admin, no password)
#   -SkipAnsible  skip the Ansible stage (Chocolatey / npm / pipx apps)
#   -SkipOffice   skip the Microsoft 365 C2R installer
#   -SkipWinget   skip the winget fallback apps
#   -SkipHotkey   skip disabling Win+Shift+S
# =====================================================================
param(
    [switch]$DryRun,
    [switch]$SkipAnsible,
    [switch]$SkipOffice,
    [switch]$SkipWinget,
    [switch]$SkipHotkey
)
$ErrorActionPreference = 'Continue'
$repoRaw = 'https://raw.githubusercontent.com/StreletALEX/.dotfiles/WinApps/WinApps'

function Write-Step { param([string]$m) Write-Host "`n=== $m ===" -ForegroundColor Cyan }
function Write-Ok   { param([string]$m) Write-Host "[+] $m" -ForegroundColor Green }
function Write-Same { param([string]$m) Write-Host "[=] $m" -ForegroundColor Yellow }
function Write-Warn2{ param([string]$m) Write-Host "[!] $m" -ForegroundColor Yellow }
function Write-Fail { param([string]$m) Write-Host "[!] $m" -ForegroundColor Red }

# Apps with NO Chocolatey (Ansible) package - the same one command
# installs these with winget instead. Everything else goes via Ansible.
# (Office is NOT here - it has its own stage with the massgrave.dev
# C2R online installer, see Stage 4.)
$wingetApps = @(
    @{ Id = 'Modrinth.ModrinthApp';      Name = 'Modrinth App' }
    @{ Id = 'Roblox.Roblox';             Name = 'Roblox' }
    @{ Id = 'Anomaly.OpenCode.Desktop';  Name = 'OpenCode Desktop' }
)

# Manual apps for which NO automated installer exists (winget/choco/npm/pip)
$manualApps = @(
    'AMD Software: Adrenalin Edition   (AMD installer from amd.com)',
    'AMD Ryzen Master                 (AMD installer from amd.com)',
    'AutoClicker                      (no package anywhere)',
    'LegacyLauncher (Minecraft)       (no package anywhere)',
    'Wand                             (no package anywhere)'
)

# ---------------------------------------------------------------------
# Locate the WinApps folder (one-liner mode downloads the repo files)
# ---------------------------------------------------------------------
function Get-WinAppsDir {
    if ($PSScriptRoot) { return $PSScriptRoot }
    $dir = Join-Path $env:TEMP 'winapps-ansible'
    $files = @(
        'ansible/site.yml', 'ansible/requirements.yml', 'ansible/inventory.ini',
        'ansible/run.sh', 'ansible/vars/apps.yml',
        'Disable-SnippingHotkey.ps1', 'apps.txt'
    )
    New-Item -ItemType Directory -Force -Path (Join-Path $dir 'ansible\vars') | Out-Null
    foreach ($f in $files) {
        $dest = Join-Path $dir ($f -replace '/', '\')
        if (Test-Path $dest) { continue }
        Invoke-WebRequest -Uri "$repoRaw/$f" -OutFile $dest -UseBasicParsing
        # bash scripts must keep LF endings or WSL cannot run them
        $content = Get-Content $dest -Raw
        $content -replace "`r`n", "`n" | Set-Content -NoNewline -Encoding ascii $dest
    }
    return $dir
}

# ---------------------------------------------------------------------
# Dry run - just print the plan
# ---------------------------------------------------------------------
if ($DryRun) {
    $winAppsDir = Get-WinAppsDir
    Write-Host '=== WinApps - DRY RUN (nothing will be installed) ===' -ForegroundColor Cyan
    Write-Host 'Stages of a real run:' -ForegroundColor Cyan
    Write-Host '  1. WSL + Ubuntu check (reboot once if WSL was just installed)'
    Write-Host '  2. WinRM HTTPS listener (only if missing)'
    Write-Host '  3. Ansible playbook from WSL:'
    $varsFile = Join-Path $winAppsDir 'ansible\vars\apps.yml'
    if (Test-Path $varsFile) {
        Get-Content $varsFile | ForEach-Object {
            if ($_ -match 'name:\s*([A-Za-z0-9._-]+),\s*human:\s*(.+?)\s*\}') {
                Write-Host "       [choco]   $($Matches[2])  ($($Matches[1]))"
            } elseif ($_ -match '^\s*-\s*(opencode-ai|bun)\s*(#.*)?$') {
                Write-Host "       [npm]     $($Matches[1])"
            }
        }
    }
    Write-Host '       [pip]     pipx'
    Write-Host '  4. Microsoft 365 x64 en-us - C2R online installer'
    Write-Host '       [office]  link read live from massgrave.dev/office_c2r_links (hardcoded fallback)'
    Write-Host '  5. winget fallback (no Chocolatey package exists):'
    foreach ($a in $wingetApps) { Write-Host "       [winget]  $($a.Name)  ($($a.Id))" }
    Write-Host '  6. Registry: DisabledHotkeys = S (kills Win+Shift+S and Win+S)'
    Write-Host "`nManual installs (nothing can automate these):" -ForegroundColor Yellow
    foreach ($m in $manualApps) { Write-Host "  - $m" -ForegroundColor Yellow }
    return
}

# ---------------------------------------------------------------------
# Admin check (WSL feature + WinRM setup need it)
# ---------------------------------------------------------------------
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    if ($PSCommandPath) {
        Write-Warn2 'Not elevated - relaunching as Administrator...'
        Start-Process powershell.exe -Verb RunAs `
            -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    } else {
        Write-Fail 'Run this from an elevated (Administrator) PowerShell.'
    }
    return
}

$winAppsDir = Get-WinAppsDir
$ansibleDir = Join-Path $winAppsDir 'ansible'

# ---------------------------------------------------------------------
# Stage 1 - WSL + Ubuntu (Ansible's controller)
# ---------------------------------------------------------------------
Write-Step 'WSL + Ubuntu (Ansible needs a Linux controller)'

function Test-WslReady {
    try { & wsl.exe --status *>$null; return ($LASTEXITCODE -eq 0) } catch { return $false }
}
function Get-WslDistros {
    try {
        & wsl.exe -l -q 2>$null | ForEach-Object { ($_ -replace "`0", '').Trim() } | Where-Object { $_ }
    } catch { @() }
}

if (Test-WslReady) {
    Write-Same 'WSL is installed.'
} else {
    Write-Host '[*] Installing WSL (Windows Subsystem for Linux)...'
    & wsl.exe --install --no-distribution 2>$null
    if (-not (Test-WslReady)) { & wsl.exe --install }
    if (-not (Test-WslReady)) {
        Write-Fail 'WSL needs a REBOOT to finish. Reboot, then run this script again.'
        return
    }
}

# Only real distros count - docker-desktop/docker-desktop-data are internal
# utility distros without bash/apt and cannot run Ansible.
$distros   = @(Get-WslDistros | Where-Object { $_ -notmatch '^docker-desktop' })
$wslDistro = $distros | Where-Object { $_ -match 'Ubuntu' } | Select-Object -First 1
if (-not $wslDistro) { $wslDistro = $distros | Select-Object -First 1 }
if (-not $wslDistro) {
    Write-Host '[*] No WSL distro found - installing Ubuntu...'
    & wsl.exe --install -d Ubuntu
    $distros   = @(Get-WslDistros)
    $wslDistro = $distros | Where-Object { $_ -match 'Ubuntu' } | Select-Object -First 1
    if (-not $wslDistro) {
        Write-Warn2 'Ubuntu is being installed: finish its first-run setup (username + password),'
        Write-Warn2 'then run this script again.'
        return
    }
}
Write-Same "Using WSL distro: $wslDistro"

# ---------------------------------------------------------------------
# Stage 2 - WinRM HTTPS listener (Ansible's way into Windows)
# ---------------------------------------------------------------------
Write-Step 'WinRM HTTPS listener (Ansible connects from WSL)'

$listenerHttps = $false
try {
    $listeners = (& winrm.exe enumerate winrm/config/listener 2>$null) -join "`n"
    $listenerHttps = ($listeners -match 'Transport = HTTPS')
} catch {}

if ($listenerHttps) {
    Write-Same 'WinRM HTTPS listener already configured.'
} else {
    Write-Host '[*] Configuring WinRM for Ansible (self-signed cert, port 5986, Basic auth)...'
    $cfgUrl = 'https://raw.githubusercontent.com/ansible/ansible-documentation/devel/examples/scripts/ConfigureRemotingForAnsible.ps1'
    $cfg    = Join-Path $env:TEMP 'ConfigureRemotingForAnsible.ps1'
    Invoke-WebRequest -Uri $cfgUrl -OutFile $cfg -UseBasicParsing
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $cfg
    if ($LASTEXITCODE -eq 0) { Write-Ok 'WinRM HTTPS listener created.' }
    else { Write-Fail 'ConfigureRemotingForAnsible.ps1 failed - see output above.' }
}

# Local accounts keep full admin rights over WinRM only with this set
# (standard requirement of every Ansible-managed Windows machine):
New-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' `
    -Name LocalAccountTokenFilterPolicy -Value 1 -PropertyType DWord -Force | Out-Null

if (-not (Get-NetFirewallRule -DisplayName 'WinRM HTTPS (WinApps/WSL)' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -DisplayName 'WinRM HTTPS (WinApps/WSL)' -Direction Inbound `
        -Action Allow -Protocol TCP -LocalPort 5986 | Out-Null
    Write-Ok 'Firewall rule for WinRM 5986 created.'
} else {
    Write-Same 'Firewall rule for WinRM 5986 already exists.'
}

# ---------------------------------------------------------------------
# Stage 3 - Ansible playbook (Chocolatey apps + npm + pipx)
# ---------------------------------------------------------------------
if (-not $SkipAnsible) {
    Write-Step 'Ansible playbook (Chocolatey apps, npm globals, pipx)'

    Write-Host ''
    Write-Host 'Ansible (inside WSL) connects back to Windows over WinRM and needs your'
    Write-Host 'Windows credentials. The password is passed to WSL via an environment'
    Write-Host 'variable and is never written to disk.' -ForegroundColor DarkGray
    $winUser = Read-Host "Windows username for WinRM (Enter = $env:USERNAME)"
    if (-not $winUser) { $winUser = $env:USERNAME }
    if (($winUser -notin (Get-LocalUser).Name) -and ($winUser -notmatch 'MicrosoftAccount\\')) {
        Write-Warn2 'That is not a local account. For a Microsoft account use: MicrosoftAccount\name@example.com'
    }
    $sec   = Read-Host "Password for $winUser" -AsSecureString
    $bstr  = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
    $plain = [Runtime.InteropServices.Marshal]::GetStringBSTR($bstr)
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)

    $env:WINAPPS_WINDOWS_USER     = $winUser
    $env:WINAPPS_ANSIBLE_PASSWORD = $plain
    $env:WSLENV = "WINAPPS_WINDOWS_USER/u:WINAPPS_ANSIBLE_PASSWORD/u"

    $drive = $ansibleDir.Substring(0, 1).ToLower()
    $wslAnsiblePath = '/mnt/' + $drive + ($ansibleDir.Substring(2).Replace('\', '/'))
    $runSh = "$wslAnsiblePath/run.sh"

    & wsl.exe -d $wslDistro -- bash $runSh
    $rc = $LASTEXITCODE
    Remove-Item Env:WINAPPS_ANSIBLE_PASSWORD -ErrorAction SilentlyContinue
    Remove-Item Env:WINAPPS_WINDOWS_USER -ErrorAction SilentlyContinue

    if ($rc -eq 0) { Write-Ok 'Ansible stage finished.' }
    else { Write-Fail "Ansible stage failed (exit $rc) - see output above." }
} else {
    Write-Step 'Ansible playbook'
    Write-Same 'Skipped (-SkipAnsible).'
}

# ---------------------------------------------------------------------
# Stage 4 - Microsoft 365 (C2R online installer from massgrave.dev)
# ---------------------------------------------------------------------
Write-Step 'Microsoft 365 (C2R online installer, link list: massgrave.dev)'

function Test-OfficeInstalled {
    try {
        $c2r = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
        return ($c2r -and $c2r.ProductReleaseIds)
    } catch { return $false }
}

function Get-OfficeC2rUrl {
    # The link can change over time - read it live from the massgrave.dev
    # link list first; if that fails, use the known O365ProPlusRetail x64 link.
    $fallbackUrl = 'https://c2rsetup.officeapps.live.com/c2r/download.aspx?ProductreleaseID=O365ProPlusRetail&platform=x64&language=en-us&version=O16GA'
    try {
        $html = (Invoke-WebRequest -Uri 'https://massgrave.dev/office_c2r_links' -UseBasicParsing).Content
        $pattern = 'https://c2rsetup\.officeapps\.live\.com/c2r/download\.aspx\?ProductreleaseID=O365ProPlusRetail&(?:amp;)?platform=x64&(?:amp;)?language=en-us[^"''<>\s]*'
        $m = [regex]::Match($html, $pattern)
        if ($m.Success) { return ($m.Value -replace '&amp;', '&') }
        Write-Warn2 'Could not read the link from massgrave.dev - using the built-in one.'
    } catch {
        Write-Warn2 'massgrave.dev unreachable - using the built-in Office link.'
    }
    return $fallbackUrl
}

if ($SkipOffice) {
    Write-Same 'Skipped (-SkipOffice).'
} elseif (Test-OfficeInstalled) {
    $c2r = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
    Write-Same "Office already installed ($($c2r.ProductReleaseIds)), skipping."
} else {
    $officeUrl = Get-OfficeC2rUrl
    Write-Host "[*] Downloading Microsoft 365 (O365ProPlusRetail x64 en-us) online installer:"
    Write-Host "    $officeUrl" -ForegroundColor DarkGray
    $officeExe = Join-Path $env:TEMP 'O365ProPlusRetail-x64.exe'
    Invoke-WebRequest -Uri $officeUrl -OutFile $officeExe -UseBasicParsing
    Write-Host '[*] Running it - this downloads and installs Office, can take a while...'
    & $officeExe
    # The bootstrapper can hand off to a background installer - wait for the
    # Office C2R registry key (up to ~40 minutes) instead of checking instantly.
    $waited = 0
    while (-not (Test-OfficeInstalled) -and $waited -lt 2400) {
        if (($waited % 60) -eq 0) { Write-Host "    ...waiting for Office install to register ($($waited / 60) min)" -ForegroundColor DarkGray }
        Start-Sleep -Seconds 15
        $waited += 15
    }
    if (Test-OfficeInstalled) {
        Write-Ok 'Microsoft 365 installed.'
    } else {
        Write-Fail 'Office was not detected. The installer may still be finishing in the background - re-run the script to verify, or use -SkipOffice.'
    }
}

# ---------------------------------------------------------------------
# Stage 5 - winget fallback (apps without a Chocolatey package)
# ---------------------------------------------------------------------
Write-Step 'winget fallback (no Chocolatey/Ansible package exists)'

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
    if (Test-Installed $Id) {
        Write-Same 'Already installed, skipping.'
        return
    }
    winget install -e --id $Id --source winget --accept-package-agreements `
        --accept-source-agreements --silent
    if ($LASTEXITCODE -eq 0) { Write-Ok "Installed $Name" }
    else { Write-Fail "Failed $Name (exit $LASTEXITCODE)" }
}

if ($SkipWinget) {
    Write-Same 'Skipped (-SkipWinget).'
} elseif (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Warn2 "winget not found - install 'App Installer' from the Microsoft Store, then re-run."
} else {
    foreach ($a in $wingetApps) { Install-App -Id $a.Id -Name $a.Name }
}

# ---------------------------------------------------------------------
# Stage 6 - disable Win+Shift+S (same registry trick as for Win+S)
# ---------------------------------------------------------------------
Write-Step 'Disable Win+Shift+S (Snipping Tool shortcut)'

if ($SkipHotkey) {
    Write-Same 'Skipped (-SkipHotkey).'
} else {
    $hotkeyScript = Join-Path $winAppsDir 'Disable-SnippingHotkey.ps1'
    if (Test-Path $hotkeyScript) {
        $advKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
        $before = (Get-ItemProperty -Path $advKey -Name DisabledHotkeys -ErrorAction SilentlyContinue).DisabledHotkeys
        & $hotkeyScript
        $after = (Get-ItemProperty -Path $advKey -Name DisabledHotkeys -ErrorAction SilentlyContinue).DisabledHotkeys
        if ($before -ne $after) {
            $ans = Read-Host 'Restart Explorer now so it takes effect immediately? (Y/n)'
            if ($ans -notmatch '^[nN]') {
                Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
                Write-Ok 'Explorer restarted - Win+Shift+S and Win+S are dead now.'
            } else {
                Write-Warn2 'The change applies at your next sign-out / reboot.'
            }
        }
    } else { Write-Warn2 'Disable-SnippingHotkey.ps1 not found next to this script.' }
}

# ---------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------
Write-Host ''
Write-Step 'Manual installs (no automated installer exists)'
foreach ($m in $manualApps) { Write-Host "  - $m" -ForegroundColor Yellow }

Write-Host ''
Write-Step 'Done'
Write-Host '  Re-run any time: every stage checks what is already installed and skips it.' -ForegroundColor DarkGray
Write-Host '  Activate Windows/Office:  irm https://get.activated.win | iex' -ForegroundColor Yellow
Write-Host '  Chris Titus winutil:      irm https://christitus.com/win | iex' -ForegroundColor Yellow
