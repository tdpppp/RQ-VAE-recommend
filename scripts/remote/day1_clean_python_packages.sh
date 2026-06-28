#!/usr/bin/env bash
set -u

cd /root/rivermind-data/RQ-VAE-Recommender || exit 1
mkdir -p logs

PYTHON_BIN="${PYTHON_BIN:-/opt/conda/bin/python}"
PIP_BIN="${PIP_BIN:-/opt/conda/bin/pip}"
SITE_PACKAGES="${SITE_PACKAGES:-/opt/conda/lib/python3.10/site-packages}"

{
  echo "===== time ====="
  date
  echo

  echo "===== package dirs before ====="
  ls -1 "$SITE_PACKAGES" | grep -Ei 'numpy|umpy|pandas|pytz|ytz|scipy|sklearn|scikit|transformers|tokenizers|huggingface' | sort || true
  echo

  echo "===== remove broken numerical/python-package dirs ====="
  rm -rf \
    "$SITE_PACKAGES/numpy" \
    "$SITE_PACKAGES/numpy-"*.dist-info \
    "$SITE_PACKAGES/numpy.libs" \
    "$SITE_PACKAGES/~umpy" \
    "$SITE_PACKAGES/~umpy-"*.dist-info \
    "$SITE_PACKAGES/pandas" \
    "$SITE_PACKAGES/pandas-"*.dist-info \
    "$SITE_PACKAGES/pytz" \
    "$SITE_PACKAGES/pytz-"*.dist-info \
    "$SITE_PACKAGES/~ytz" \
    "$SITE_PACKAGES/~ytz-"*.dist-info \
    "$SITE_PACKAGES/scipy" \
    "$SITE_PACKAGES/scipy-"*.dist-info \
    "$SITE_PACKAGES/scipy.libs" \
    "$SITE_PACKAGES/sklearn" \
    "$SITE_PACKAGES/scikit_learn-"*.dist-info \
    "$SITE_PACKAGES/scikit_learn.libs"
  echo

  echo "===== install pinned numerical stack ====="
  "$PIP_BIN" install --no-cache-dir \
    "numpy==1.24.3" \
    "pandas==1.5.3" \
    "pytz==2023.3.post1" \
    "scipy==1.10.1" \
    "scikit-learn==1.3.2"
  echo

  echo "===== install/confirm remaining runtime deps ====="
  "$PIP_BIN" install --no-cache-dir \
    "aiohttp>=3.8" \
    "pyparsing>=2.4.7" \
    "transformers==4.41.2" \
    "tokenizers==0.19.1" \
    "huggingface-hub==0.23.5"
  echo

  echo "===== import check ====="
  "$PYTHON_BIN" - <<'PY'
import torch, numpy, pandas, pytz, scipy, sklearn, polars, gin, accelerate, wandb, transformers, tokenizers
print("torch", torch.__version__, torch.cuda.is_available(), torch.version.cuda)
if torch.cuda.is_available():
    print("gpu", torch.cuda.get_device_name(0))
print("numpy", numpy.__version__)
print("pandas", pandas.__version__)
print("pytz", pytz.__version__)
print("scipy", scipy.__version__)
print("sklearn", sklearn.__version__)
print("polars", polars.__version__)
print("transformers", transformers.__version__)
print("tokenizers", tokenizers.__version__)
print("basic imports ok")
PY
  echo

  echo "===== sentence_transformers check ====="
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
  echo

  echo "===== package dirs after ====="
  ls -1 "$SITE_PACKAGES" | grep -Ei 'numpy|umpy|pandas|pytz|ytz|scipy|sklearn|scikit' | sort || true
} 2>&1 | tee logs/day1_clean_python_packages.log
