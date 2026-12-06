# =====================================================================
# Removes the Win+Shift+S global shortcut (Snipping Tool screen snip)
# with the same registry trick used for Win+S:
#
#   HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced
#       DisabledHotkeys (REG_SZ) = "S"
#
# Windows disables EVERY Win+<modifier>+S combination for each letter
# listed there, so "S" kills Win+Shift+S AND Win+S at the same time.
# Takes effect after Explorer restarts (-RestartExplorer) or a reboot.
#
# Usage:
#   .\Disable-SnippingHotkey.ps1                     # disable Win+Shift+S / Win+S
#   .\Disable-SnippingHotkey.ps1 -RestartExplorer    # also apply immediately
#   .\Disable-SnippingHotkey.ps1 -Restore            # bring the shortcut back
#   .\Disable-SnippingHotkey.ps1 -Keys X             # disable a different letter
#   .\Disable-SnippingHotkey.ps1 -Keys X,Y -Restore  # restore several letters
# =====================================================================
param(
    [string[]]$Keys = @('S'),
    [switch]$Restore,
    [switch]$RestartExplorer
)

$regPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$name    = 'DisabledHotkeys'

# Normalize: single uppercase letters only
$letters = $Keys | ForEach-Object { $_.Trim().ToUpper() } |
           Where-Object { $_ -match '^[A-Z]$' } | Select-Object -Unique

if (-not $letters) {
    Write-Host '[!] No valid letters given (use a-z).' -ForegroundColor Red
    return
}

# Read the existing value (may be String or DWORD depending on how it was created)
$existing = ''
$prop = Get-ItemProperty -Path $regPath -Name $name -ErrorAction SilentlyContinue
if ($prop) { $existing = [string]$prop.$name }
$existingChars = $existing.ToUpper().ToCharArray() | ForEach-Object { [string]$_ }

if ($Restore) {
    $kept = $existingChars | Where-Object { $letters -notcontains $_ } |
            Where-Object { $_ -match '^[A-Z]$' } | Select-Object -Unique
    $new = -join ($kept | Sort-Object)
    if ($new) {
        New-ItemProperty -Path $regPath -Name $name -Value $new -PropertyType String -Force | Out-Null
        Write-Host "[+] DisabledHotkeys = '$new' (restored: $($letters -join ', '))" -ForegroundColor Green
    } else {
        Remove-ItemProperty -Path $regPath -Name $name -ErrorAction SilentlyContinue
        Write-Host '[+] DisabledHotkeys removed - all hotkeys restored.' -ForegroundColor Green
    }
} else {
    $all = @($existingChars) + @($letters)
    $new = -join ($all | Where-Object { $_ -match '^[A-Z]$' } | Select-Object -Unique | Sort-Object)
    if ($new -eq ($existing.ToUpper())) {
        Write-Host "[=] Nothing to do: DisabledHotkeys is already '$new'." -ForegroundColor Yellow
    } else {
        New-ItemProperty -Path $regPath -Name $name -Value $new -PropertyType String -Force | Out-Null
        Write-Host "[+] DisabledHotkeys = '$new' -> Win+Shift+S and Win+$($letters -join '/') are disabled." -ForegroundColor Green
    }
}

if ($RestartExplorer) {
    Write-Host '[*] Restarting Explorer to apply the change...' -ForegroundColor Cyan
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    Write-Host '[+] Done. If the shortcut still works, reboot once.' -ForegroundColor Green
} else {
    Write-Host '[i] Sign out / reboot (or re-run with -RestartExplorer) for it to take effect.' -ForegroundColor DarkGray
}
