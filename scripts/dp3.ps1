param(
    [Parameter(Position = 0)]
    [ValidateSet(
        "push",
        "pull",
        "status",
        "gpu",
        "disk",
        "install-no-torch",
        "repair-python",
        "fix-transformers",
        "fix-numpy",
        "clean-python-packages",
        "download-sentence-t5",
        "eval-smoke",
        "full-eval",
        "run-debug",
        "tail-status",
        "tail-install",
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
    "install-no-torch" {
        Push-Files
        Invoke-Remote "bash scripts/remote/day1_install_no_torch.sh"
        Pull-Files
    }
    "repair-python" {
        Push-Files
        Invoke-Remote "bash scripts/remote/day1_repair_python.sh"
        Pull-Files
    }
    "fix-transformers" {
        Push-Files
        Invoke-Remote "bash scripts/remote/day1_fix_transformers.sh"
        Pull-Files
    }
    "fix-numpy" {
        Push-Files
        Invoke-Remote "bash scripts/remote/day1_fix_numpy.sh"
        Pull-Files
    }
    "clean-python-packages" {
        Push-Files
        Invoke-Remote "bash scripts/remote/day1_clean_python_packages.sh"
        Pull-Files
    }
    "download-sentence-t5" {
        Push-Files
        Invoke-Remote "bash scripts/remote/day1_download_sentence_t5.sh"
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
    "tail-install" {
        Invoke-Remote "tail -n $TailLines logs/day1_install_no_torch.log"
    }
    "tail-debug" {
        Invoke-Remote "tail -n $TailLines logs/day1_decoder_debug.log"
    }
}
