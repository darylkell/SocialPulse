param(
    [string]$AddOnsDir = "C:\Program Files (x86)\World of Warcraft Forever\World of Warcraft\_forever_\Interface\AddOns"
)

$source = Join-Path $PSScriptRoot "PulseWatch"
$dest = Join-Path $AddOnsDir "PulseWatch"

if (-not (Test-Path $AddOnsDir)) {
    Write-Error "WoW AddOns directory not found: $AddOnsDir"
    exit 1
}

Copy-Item -Path $source -Destination $dest -Recurse -Force
Write-Host "Deployed PulseWatch to $dest — run /reload in WoW."
