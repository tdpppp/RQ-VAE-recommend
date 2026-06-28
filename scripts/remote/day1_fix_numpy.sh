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
for name in ["torch", "numpy", "pandas", "scipy", "sklearn", "transformers", "tokenizers"]:
    try:
        mod = __import__(name)
        print(name, getattr(mod, "__version__", "no __version__"))
    except Exception as e:
        print(name + "_error", repr(e))
PY
  echo

  echo "===== force numpy/pandas stack back to project-compatible versions ====="
  "$PIP_BIN" install --no-cache-dir --force-reinstall \
    "numpy==1.24.3" \
    "pandas==1.5.3" \
    "scipy==1.10.1" \
    "scikit-learn==1.3.2"
  echo

  echo "===== ensure torch_geometric runtime deps ====="
  "$PIP_BIN" install --no-cache-dir "aiohttp>=3.8" "pyparsing>=2.4.7"
  echo

  echo "===== re-pin transformers stack without dependency resolver upgrades ====="
  "$PIP_BIN" install --no-cache-dir --no-deps --force-reinstall \
    "transformers==4.41.2" \
    "tokenizers==0.19.1" \
    "huggingface-hub==0.23.5"
  echo

  echo "===== import check ====="
  "$PYTHON_BIN" - <<'PY'
import torch, numpy, pandas, scipy, sklearn, polars, gin, accelerate, wandb, transformers, tokenizers
print("torch", torch.__version__, torch.cuda.is_available(), torch.version.cuda)
if torch.cuda.is_available():
    print("gpu", torch.cuda.get_device_name(0))
print("numpy", numpy.__version__)
print("pandas", pandas.__version__)
print("scipy", scipy.__version__)
print("sklearn", sklearn.__version__)
print("polars", polars.__version__)
print("transformers", transformers.__version__)
print("tokenizers", tokenizers.__version__)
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
} 2>&1 | tee logs/day1_fix_numpy.log
