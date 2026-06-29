param(
    [Parameter(Position = 0)]
    [ValidateSet(
        "push",
        "pull",
        "status",
        "gpu",
        "disk",
        "download-sentence-t5",
        "inspect-data",
        "eval-smoke",
        "full-eval",
        "run-debug",
        "tail-status",
        "tail-inspect",
        "tail-debug"
    )]
    [string]$Action = "status",

    [string]$RemoteHost = "DP3",
    [string]$RemoteRoot = "/root/rivermind-data/RQ-VAE-Recommender",
    [string]$LocalRoot = "D:\GitHub\RQ-VAE-Recommender",
    [int]$TailLines = 120
)

$ErrorActionPreference = "Stop"

function Invoke-Remote {
    param([string]$Command)
    ssh $RemoteHost "cd '$RemoteRoot' && $Command"
}

function Push-Files {
    powershell -ExecutionPolicy Bypass -File (Join-Path $LocalRoot "scripts\sync_to_dp3.ps1") `
        -RemoteHost $RemoteHost `
        -RemoteRoot $RemoteRoot `
        -LocalRoot $LocalRoot
}

function Pull-Files {
    New-Item -ItemType Directory -Force -Path (Join-Path $LocalRoot "logs") | Out-Null
    New-Item -ItemType Directory -Force -Path (Join-Path $LocalRoot "configs") | Out-Null

    ssh $RemoteHost "mkdir -p '$RemoteRoot/logs'" | Out-Null
    scp "${RemoteHost}:$RemoteRoot/reproduce_log.md" (Join-Path $LocalRoot "reproduce_log.md")
    ssh $RemoteHost "test -f '$RemoteRoot/project_plan.md'" | Out-Null
    if ($LASTEXITCODE -eq 0) {
        scp "${RemoteHost}:$RemoteRoot/project_plan.md" (Join-Path $LocalRoot "project_plan.md")
    }
    ssh $RemoteHost "test -f '$RemoteRoot/code_reading_notes.md'" | Out-Null
    if ($LASTEXITCODE -eq 0) {
        scp "${RemoteHost}:$RemoteRoot/code_reading_notes.md" (Join-Path $LocalRoot "code_reading_notes.md")
    }
    scp "${RemoteHost}:$RemoteRoot/configs/decoder_amazon_debug.gin" (Join-Path $LocalRoot "configs\decoder_amazon_debug.gin")
    scp -r "${RemoteHost}:$RemoteRoot/logs/." (Join-Path $LocalRoot "logs")
}

switch ($Action) {
    "push" {
        Push-Files
    }
    "pull" {
        Pull-Files
    }
    "status" {
        Push-Files
        Invoke-Remote "bash scripts/remote/day1_status.sh"
        Pull-Files
    }
    "gpu" {
        Invoke-Remote "nvidia-smi"
    }
    "disk" {
        Invoke-Remote "df -h && du -sh . logs dataset out 2>/dev/null || true"
    }
    "download-sentence-t5" {
        Push-Files
        Invoke-Remote "bash scripts/remote/day1_download_sentence_t5.sh"
        Pull-Files
    }
    "inspect-data" {
        Push-Files
        Invoke-Remote "bash scripts/remote/day2_inspect_data.sh"
        Pull-Files
    }
    "eval-smoke" {
        Push-Files
        Invoke-Remote "bash scripts/remote/day2_eval_smoke.sh"
        Pull-Files
    }
    "full-eval" {
        Push-Files
        Invoke-Remote "bash scripts/remote/day2_full_eval.sh"
        Pull-Files
    }
    "run-debug" {
        Push-Files
        Invoke-Remote "bash scripts/remote/day1_run_decoder_debug.sh"
        Pull-Files
    }
    "tail-status" {
        Invoke-Remote "tail -n $TailLines logs/day1_status.log"
    }
    "tail-inspect" {
        Invoke-Remote "tail -n $TailLines logs/day2_inspect_data.log"
    }
    "tail-debug" {
        Invoke-Remote "tail -n $TailLines logs/day1_decoder_debug.log"
    }
}
