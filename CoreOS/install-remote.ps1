# Usage: .\install-coreos-telegraf.ps1 <live-iso-host-ip> [target-disk] [http-port]
# Example: .\install-coreos-telegraf.ps1 192.168.1.50 "\\.\PhysicalDrive0" 8000

param(
    [Parameter(Mandatory=$true)]
    [string]$TargetIP,
    
    [Parameter(Mandatory=$false)]
    [string]$TargetDisk = "\\.\PhysicalDrive0",
    
    [Parameter(Mandatory=$false)]
    [int]$HttpPort = 8000
)

$ErrorActionPreference = "Stop"

$BuFile = "telegraf.bu"
$IgnFile = "config.ign"

# Validate that the .bu file exists
if (-not (Test-Path $BuFile)) {
    Write-Error "Error: $BuFile not found in current directory."
    exit 1
}

# Determine the source IP toward the target IP
try {
    $Route = Get-NetRoute -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue | 
             Select-Object -First 1
    if ($Route) {
        $HostIP = $Route | Get-NetIPAddress | 
                   Where-Object { $_.AddressFamily -eq 'IPv4' } | 
                   Select-Object -ExpandProperty IPAddress
    }
    
    if ([string]::IsNullOrEmpty($HostIP)) {
        Write-Error "Error: Could not determine source IP toward $TargetIP."
        exit 1
    }
} catch {
    Write-Error "Error: Could not determine source IP toward $TargetIP."
    exit 1
}

Write-Host "Compiling $BuFile -> $IgnFile using Butane..."
Get-Content $BuFile | & podman run --rm -i -v "$(Get-Location):/work:Z" -w /work quay.io/coreos/butane:release `
    --pretty --strict | Out-File $IgnFile

Write-Host "Serving $IgnFile on http://${HostIP}:${HttpPort}/${IgnFile} ..."

# Start Python HTTP server in background
$HttpProcess = Start-Process -FilePath "python" -ArgumentList "-m http.server $HttpPort --bind $HostIP" `
    -NoNewWindow -RedirectStandardOutput "$env:TEMP\fcos-ign-http.log" -RedirectStandardError "$env:TEMP\fcos-ign-http.log" -PassThru

# Register cleanup on exit
$DebugPreference = "Continue"
trap { 
    if ($HttpProcess) {
        Stop-Process -Id $HttpProcess.Id -ErrorAction SilentlyContinue
    }
}

Start-Sleep -Seconds 1

Write-Host "Installing Fedora CoreOS onto ${TargetIP}:${TargetDisk} ..."
ssh -o StrictHostKeyChecking=accept-new "core@${TargetIP}" `
    "sudo coreos-installer install '${TargetDisk}' --ignition-url 'http://${HostIP}:${HttpPort}/${IgnFile}' --insecure-ignition && sudo reboot"

Write-Host "Installation triggered. Wait for ${TargetIP} to reboot into the provisioned system."

# Cleanup
Stop-Process -Id $HttpProcess.Id -ErrorAction SilentlyContinue
