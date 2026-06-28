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

  echo "===== python path ====="
  command -v python || true
  command -v "$PYTHON_BIN" || true
  "$PYTHON_BIN" --version
  echo

  echo "===== disk before ====="
  df -h
  echo

  echo "===== clean pip cache ====="
  "$PIP_BIN" cache purge || true
  rm -rf /tmp/pip-* || true
  echo

  echo "===== repair numpy ====="
  "$PIP_BIN" install --no-cache-dir --force-reinstall numpy==1.24.3
  echo

  echo "===== install core dependencies without torch stack ====="
  "$PIP_BIN" install --no-cache-dir \
    accelerate==0.31.0 \
    gin_config==0.5.0 \
    einops==0.8.0 \
    pandas==1.5.3 \
    polars==1.9.0 \
    sentence_transformers==3.3.1 \
    tlparse==0.3.30 \
    tqdm==4.65.0 \
    wandb==0.19.0
  echo

  echo "===== install torch_geometric without touching torch ====="
  "$PIP_BIN" install --no-cache-dir --no-deps torch_geometric==2.6.1
  echo

  echo "===== import check ====="
  "$PYTHON_BIN" - <<'PY'
import torch, numpy, pandas, polars, gin, accelerate, wandb
print("torch", torch.__version__, torch.cuda.is_available(), torch.version.cuda)
if torch.cuda.is_available():
    print("gpu", torch.cuda.get_device_name(0))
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
  echo

  echo "===== disk after ====="
  df -h
} 2>&1 | tee logs/day1_repair_python.log
