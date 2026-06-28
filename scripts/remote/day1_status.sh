#!/usr/bin/env bash
set -u

cd /root/rivermind-data/RQ-VAE-Recommender || exit 1

mkdir -p logs

PYTHON_BIN="${PYTHON_BIN:-/opt/conda/bin/python}"

{
  echo "===== time ====="
  date
  echo

  echo "===== path ====="
  pwd
  echo

  echo "===== disk ====="
  df -h
  echo

  echo "===== files ====="
  ls
  echo
  ls configs
  echo
  ls trained_models/rqvae_amazon_beauty
  echo

  echo "===== python ====="
  command -v python || true
  command -v "$PYTHON_BIN" || true
  "$PYTHON_BIN" --version
  echo

  echo "===== torch ====="
  "$PYTHON_BIN" - <<'PY'
import torch
print("torch", torch.__version__)
print("cuda_available", torch.cuda.is_available())
print("torch_cuda", torch.version.cuda)
if torch.cuda.is_available():
    print("gpu", torch.cuda.get_device_name(0))
PY
  echo

  echo "===== nvidia-smi ====="
  nvidia-smi
} 2>&1 | tee logs/day1_status.log
