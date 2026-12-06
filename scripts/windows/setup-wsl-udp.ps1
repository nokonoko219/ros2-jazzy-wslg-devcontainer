<#
.SYNOPSIS
  Setup WSL2 Mirrored networking + Hyper-V / Windows Firewall rules for MCU <-> Windows <-> WSL2 <-> Docker UDP communication.

.DESCRIPTION
  Run this script in an elevated (Administrator) PowerShell terminal on Windows 11.
  1. Ensures %USERPROFILE%\.wslconfig has networkingMode=mirrored under [wsl2].
  2. Adds Hyper-V Firewall inbound UDP allow rule for WSL2.
  3. Adds Windows Defender Firewall inbound UDP allow rule.

.EXAMPLE
  .\setup-wsl-udp.ps1
  .\setup-wsl-udp.ps1 -Ports 4001,4002,5000
  .\setup-wsl-udp.ps1 -AllowAllWslInbound
#>

param(
    [string[]]$Ports = @("4001", "4002"),
    [switch]$AllowAllWslInbound
)

$ErrorActionPreference = "Stop"

# Check Administrator privilege
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "This script must be run as Administrator. Right-click PowerShell -> 'Run as administrator'."
    exit 1
}

$wslConfigPath = Join-Path $env:USERPROFILE ".wslconfig"
$wslConfigChanged = $false

Write-Host "[1/3] Checking $wslConfigPath ..." -ForegroundColor Cyan
if (-not (Test-Path $wslConfigPath)) {
    @"
[wsl2]
networkingMode=mirrored
"@ | Set-Content -Path $wslConfigPath -Encoding UTF8
    $wslConfigChanged = $true
    Write-Host "  Created .wslconfig with networkingMode=mirrored" -ForegroundColor Green
} else {
    $content = Get-Content -Path $wslConfigPath -Raw
    if ($content -match "(?im)^\s*networkingMode\s*=\s*mirrored\s*$") {
        Write-Host "  networkingMode=mirrored is already configured." -ForegroundColor Green
    } elseif ($content -match "(?im)^\s*networkingMode\s*=.*$") {
        $content = [regex]::Replace($content, "(?im)^\s*networkingMode\s*=.*$", "networkingMode=mirrored")
        Set-Content -Path $wslConfigPath -Value $content -Encoding UTF8
        $wslConfigChanged = $true
        Write-Host "  Updated networkingMode to mirrored." -ForegroundColor Green
    } elseif ($content -match "(?im)^\s*\[wsl2\]\s*$") {
        $content = [regex]::Replace($content, "(?im)(^\s*\[wsl2\]\s*$)", "`$1`r`nnetworkingMode=mirrored")
        Set-Content -Path $wslConfigPath -Value $content -Encoding UTF8
        $wslConfigChanged = $true
        Write-Host "  Added networkingMode=mirrored under [wsl2]." -ForegroundColor Green
    } else {
        Add-Content -Path $wslConfigPath -Value "`r`n[wsl2]`r`nnetworkingMode=mirrored" -Encoding UTF8
        $wslConfigChanged = $true
        Write-Host "  Appended [wsl2] networkingMode=mirrored." -ForegroundColor Green
    }
}

$wslVmCreatorId = "{40E0AC32-46A5-438A-A0B2-2B479E8F2E90}"

# Normalize ports so both "-File ... -Ports 4001,4002" (single string) and direct array calls work.
$portStrings = @()
foreach ($entry in $Ports) {
    foreach ($token in ($entry -split '[,\s]+')) {
        $t = $token.Trim()
        if ($t -ne "") {
            if ($t -match '^(\d+)(-(\d+))?$') {
                $startPort = [int]$Matches[1]
                $endPort = if ($Matches[3]) { [int]$Matches[3] } else { $startPort }
                if ($startPort -lt 1 -or $startPort -gt 65535 -or $endPort -lt 1 -or $endPort -gt 65535 -or $startPort -gt $endPort) {
                    Write-Error "Invalid port or range: '$t' (must be 1-65535)."
                    exit 1
                }
                $portStrings += $t
            } else {
                Write-Error "Invalid port specification: '$t' (expected port number like 4002 or range like 4001-4002)."
                exit 1
            }
        }
    }
}
$portStrings = [string[]]$portStrings

Write-Host "[2/3] Configuring Hyper-V Firewall (WSL2 inbound UDP) ..." -ForegroundColor Cyan
if ($AllowAllWslInbound) {
    Set-NetFirewallHyperVVMSetting -Name $wslVmCreatorId -DefaultInboundAction Allow
    Write-Host "  Set WSL2 Hyper-V Firewall DefaultInboundAction = Allow." -ForegroundColor Green
} else {
    $hvRuleName = "WSL2-ROS2-UDP-Inbound"
    $existingHvRule = Get-NetFirewallHyperVRule -Name $hvRuleName -ErrorAction SilentlyContinue
    if ($existingHvRule) {
        Remove-NetFirewallHyperVRule -Name $hvRuleName
    }
    New-NetFirewallHyperVRule `
        -Name $hvRuleName `
        -DisplayName "WSL2 ROS2 UDP Inbound ($($portStrings -join ','))" `
        -Direction Inbound `
        -VMCreatorId $wslVmCreatorId `
        -Protocol UDP `
        -LocalPorts $portStrings `
        -Action Allow | Out-Null
    Write-Host "  Added Hyper-V Firewall rule '$hvRuleName' for UDP ports: $($portStrings -join ', ')" -ForegroundColor Green
}

Write-Host "[3/3] Configuring Windows Defender Firewall (inbound UDP) ..." -ForegroundColor Cyan
$winRuleName = "ROS2-MCU-UDP-Inbound"
$existingWinRule = Get-NetFirewallRule -Name $winRuleName -ErrorAction SilentlyContinue
if ($existingWinRule) {
    Remove-NetFirewallRule -Name $winRuleName
}
New-NetFirewallRule `
    -Name $winRuleName `
    -DisplayName "ROS2 MCU UDP Inbound ($($portStrings -join ','))" `
    -Direction Inbound `
    -Protocol UDP `
    -LocalPort $portStrings `
    -Action Allow `
    -Profile Any | Out-Null
Write-Host "  Added Windows Firewall rule '$winRuleName' for UDP ports: $($portStrings -join ', ')" -ForegroundColor Green

Write-Host ""
Write-Host "Done!" -ForegroundColor Green
if ($wslConfigChanged) {
    Write-Host "NOTE: .wslconfig was modified. Run 'wsl --shutdown' and restart WSL/Docker for Mirrored networking to take effect." -ForegroundColor Yellow
}
Write-Host "NOTE: If using Docker Desktop, ensure 'Settings -> Resources -> Network -> Enable host networking' is enabled." -ForegroundColor Yellow
