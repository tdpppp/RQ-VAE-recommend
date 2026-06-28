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

  echo "===== versions before ====="
  "$PYTHON_BIN" - <<'PY' || true
import torch
print("torch", torch.__version__, torch.cuda.is_available(), torch.version.cuda)
try:
    import numpy
    print("numpy", numpy.__version__)
except Exception as e:
    print("numpy_error", repr(e))
try:
    import transformers
    print("transformers", transformers.__version__)
except Exception as e:
    print("transformers_error", repr(e))
try:
    import tokenizers
    print("tokenizers", tokenizers.__version__)
except Exception as e:
    print("tokenizers_error", repr(e))
PY
  echo

  echo "===== clean cache ====="
  "$PIP_BIN" cache purge || true
  rm -rf /tmp/pip-* || true
  echo

  echo "===== pin transformers stack compatible with torch 2.1 ====="
  "$PIP_BIN" install --no-cache-dir --force-reinstall \
    "transformers==4.41.2" \
    "tokenizers==0.19.1" \
    "huggingface-hub==0.23.5"
  echo

  echo "===== import check ====="
  "$PYTHON_BIN" - <<'PY'
import torch, numpy, pandas, polars, gin, accelerate, wandb, transformers, tokenizers
print("torch", torch.__version__, torch.cuda.is_available(), torch.version.cuda)
if torch.cuda.is_available():
    print("gpu", torch.cuda.get_device_name(0))
print("numpy", numpy.__version__)
print("pandas", pandas.__version__)
print("polars", polars.__version__)
print("transformers", transformers.__version__)
print("tokenizers", tokenizers.__version__)
print("basic imports ok")
PY
  echo

  echo "===== sentence transformer import check ====="
  "$PYTHON_BIN" - <<'PY'
from sentence_transformers import SentenceTransformer
print("sentence_transformers import ok")
PY
  echo

  echo "===== project import check ====="
  "$PYTHON_BIN" - <<'PY'
import data.processed
import modules.model
import evaluate.metrics
print("project imports ok")
PY
} 2>&1 | tee logs/day1_fix_transformers.log
