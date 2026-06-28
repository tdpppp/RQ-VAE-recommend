param(
    [string]$RemoteHost = "DP3",
    [string]$RemoteRoot = "/root/rivermind-data/RQ-VAE-Recommender",
    [string]$LocalRoot = "D:\GitHub\RQ-VAE-Recommender",
    [int]$IntervalSeconds = 60
)

$ErrorActionPreference = "Continue"

New-Item -ItemType Directory -Force -Path (Join-Path $LocalRoot "logs") | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $LocalRoot "configs") | Out-Null

Write-Host "Sync from ${RemoteHost}:$RemoteRoot"
Write-Host "Sync to   $LocalRoot"
Write-Host "Interval  $IntervalSeconds seconds"
Write-Host "Press Ctrl+C to stop."

while ($true) {
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Write-Host "[$ts] syncing..."

    ssh $RemoteHost "mkdir -p '$RemoteRoot/logs'" | Out-Null

    scp "${RemoteHost}:$RemoteRoot/reproduce_log.md" (Join-Path $LocalRoot "reproduce_log.md")
    scp "${RemoteHost}:$RemoteRoot/configs/decoder_amazon_debug.gin" (Join-Path $LocalRoot "configs\decoder_amazon_debug.gin")
    scp -r "${RemoteHost}:$RemoteRoot/logs/." (Join-Path $LocalRoot "logs")

    Start-Sleep -Seconds $IntervalSeconds
}
