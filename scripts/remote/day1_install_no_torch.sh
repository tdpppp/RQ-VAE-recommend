#!/usr/bin/env bash
set -u

cd /root/rivermind-data/RQ-VAE-Recommender || exit 1
mkdir -p logs

PYTHON_BIN="${PYTHON_BIN:-/opt/conda/bin/python}"
PIP_BIN="${PIP_BIN:-/opt/conda/bin/pip}"

{
  echo "===== time ====="
  date
  echo

  echo "===== clean pip cache ====="
  "$PIP_BIN" cache purge || true
  rm -rf /tmp/pip-* || true
  echo

  echo "===== torch before install ====="
  "$PYTHON_BIN" - <<'PY'
import torch
print("torch", torch.__version__)
print("cuda_available", torch.cuda.is_available())
print("torch_cuda", torch.version.cuda)
if torch.cuda.is_available():
    print("gpu", torch.cuda.get_device_name(0))
PY
  echo

  echo "===== create requirements_day1_no_torch.txt ====="
  grep -v -E '^(torch|torchvision|triton)' requirements.txt > requirements_day1_no_torch.txt
  cat requirements_day1_no_torch.txt
  echo

  echo "===== pip install without torch stack ====="
  "$PIP_BIN" install --no-cache-dir -r requirements_day1_no_torch.txt
  echo

  echo "===== import check ====="
  "$PYTHON_BIN" - <<'PY'
import torch, numpy, pandas, polars, gin, accelerate, wandb
print("torch", torch.__version__, torch.cuda.is_available(), torch.version.cuda)
print("numpy", numpy.__version__)
print("pandas", pandas.__version__)
print("polars", polars.__version__)
print("basic imports ok")
PY
  echo

  echo "===== project import check ====="
  "$PYTHON_BIN" - <<'PY'
import data.processed
import modules.model
import evaluate.metrics
print("project imports ok")
PY
} 2>&1 | tee logs/day1_install_no_torch.log
