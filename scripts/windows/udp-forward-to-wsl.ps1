<#
.SYNOPSIS
  Lightweight Windows -> WSL2/Docker UDP forwarder (for NAT networking mode or fallback).

.DESCRIPTION
  Windows 'netsh interface portproxy' only supports TCP and cannot forward UDP.
  Use this script if WSL2 is running in NAT mode (not Mirrored) and you need to forward
  incoming UDP packets from an MCU on the Windows NIC to WSL2 / Docker (network_mode: host).

.EXAMPLE
  .\udp-forward-to-wsl.ps1
  .\udp-forward-to-wsl.ps1 -Ports 4002 -ShowPackets
  .\udp-forward-to-wsl.ps1 -Ports 4001,4002 -WslDistro Ubuntu-24.04 -TargetIp 172.20.10.2
#>

param(
    [string[]]$Ports = @("4002"),
    [string]$WslDistro = "Ubuntu-24.04",
    [string]$TargetIp = "",
    [switch]$ShowPackets
)

$ErrorActionPreference = "Stop"

# Normalize ports so both "-File ... -Ports 4001,4002" and direct array calls work.
$portNumbers = @()
foreach ($entry in $Ports) {
    foreach ($token in ($entry -split '[,\s]+')) {
        $t = $token.Trim()
        if ($t -ne "") {
            $num = 0
            if (-not [int]::TryParse($t, [ref]$num) -or $num -lt 1 -or $num -gt 65535) {
                Write-Error "Invalid port: '$t' (must be 1-65535)."
                exit 1
            }
            $portNumbers += $num
        }
    }
}

if ([string]::IsNullOrWhiteSpace($TargetIp)) {
    Write-Host "Detecting WSL2 IP for distro '$WslDistro'..." -ForegroundColor Cyan
    $rawIp = (wsl -d $WslDistro -- hostname -I 2>$null)
    if (-not $rawIp) {
        Write-Error "Failed to detect WSL2 IP. Specify -TargetIp manually or check 'wsl -l -v'."
        exit 1
    }
    $TargetIp = ($rawIp.Trim() -split "\s+")[0]
}

Write-Host "Forwarding UDP ports [$($portNumbers -join ', ')] -> ${TargetIp} (Ctrl+C to stop)" -ForegroundColor Green

$jobs = @()
try {
    foreach ($port in $portNumbers) {
        $jobs += Start-Job -ScriptBlock {
            param($ListenPort, $DestIp, $VerboseLog)
            $listener = New-Object System.Net.Sockets.UdpClient($ListenPort)
            $sender = New-Object System.Net.Sockets.UdpClient
            $remoteEp = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)
            try {
                while ($true) {
                    $bytes = $listener.Receive([ref]$remoteEp)
                    [void]$sender.Send($bytes, $bytes.Length, $DestIp, $ListenPort)
                    if ($VerboseLog) {
                        Write-Output "[UDP :$ListenPort] $($remoteEp.Address):$($remoteEp.Port) -> ${DestIp}:$ListenPort ($($bytes.Length) bytes)"
                    }
                }
            } finally {
                $listener.Close()
                $sender.Close()
            }
        } -ArgumentList $port, $TargetIp, [bool]$ShowPackets
    }

    while ($true) {
        foreach ($job in $jobs) {
            Receive-Job -Job $job
            if ($job.State -eq "Failed") {
                Write-Error "Forwarder job failed."
                break
            }
        }
        Start-Sleep -Milliseconds 100
    }
} finally {
    Write-Host "`nStopping UDP forwarder..." -ForegroundColor Yellow
    foreach ($job in $jobs) {
        Stop-Job -Job $job -ErrorAction SilentlyContinue
        Remove-Job -Job $job -Force -ErrorAction SilentlyContinue
    }
}
