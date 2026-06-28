param(
    [string]$RemoteHost = "DP3",
    [string]$RemoteRoot = "/root/rivermind-data/RQ-VAE-Recommender",
    [string]$LocalRoot = "D:\GitHub\RQ-VAE-Recommender"
)

$ErrorActionPreference = "Stop"

Write-Host "Sync to ${RemoteHost}:$RemoteRoot"
Write-Host "Sync from $LocalRoot"

ssh $RemoteHost "mkdir -p '$RemoteRoot/scripts/remote' '$RemoteRoot/configs' '$RemoteRoot/logs' '$RemoteRoot/results'"

scp (Join-Path $LocalRoot ".gitignore") "${RemoteHost}:$RemoteRoot/.gitignore"
scp (Join-Path $LocalRoot "configs\decoder_amazon_debug.gin") "${RemoteHost}:$RemoteRoot/configs/decoder_amazon_debug.gin"
scp (Join-Path $LocalRoot "reproduce_log.md") "${RemoteHost}:$RemoteRoot/reproduce_log.md"
scp (Join-Path $LocalRoot "results\decoder_eval_results.md") "${RemoteHost}:$RemoteRoot/results/decoder_eval_results.md"
scp (Join-Path $LocalRoot "data\preprocessing.py") "${RemoteHost}:$RemoteRoot/data/preprocessing.py"
scp (Join-Path $LocalRoot "modules\model.py") "${RemoteHost}:$RemoteRoot/modules/model.py"

Get-ChildItem -Path (Join-Path $LocalRoot "scripts\remote") -Filter "*.sh" | ForEach-Object {
    scp $_.FullName "${RemoteHost}:$RemoteRoot/scripts/remote/$($_.Name)"
}

ssh $RemoteHost "chmod +x '$RemoteRoot/scripts/remote/'*.sh"

Write-Host "Done."
