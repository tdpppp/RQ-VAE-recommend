#!/usr/bin/env bash
set -u

cd /root/rivermind-data/RQ-VAE-Recommender || exit 1
mkdir -p logs

export HF_HOME="${HF_HOME:-/root/rivermind-data/cache/huggingface}"
export HF_ENDPOINT="${HF_ENDPOINT:-https://hf-mirror.com}"
export TRANSFORMERS_CACHE="${TRANSFORMERS_CACHE:-/root/rivermind-data/cache/transformers}"

PYTHON_BIN="${PYTHON_BIN:-/opt/conda/bin/python}"

{
  echo "===== time ====="
  date
  echo

  echo "===== hf env ====="
  echo "HF_HOME=$HF_HOME"
  echo "HF_ENDPOINT=$HF_ENDPOINT"
  echo "TRANSFORMERS_CACHE=$TRANSFORMERS_CACHE"
  echo

  echo "===== list repo files ====="
  "$PYTHON_BIN" - <<'PY'
import os
from huggingface_hub import HfApi
api = HfApi(endpoint=os.environ.get("HF_ENDPOINT"))
files = api.list_repo_files("sentence-transformers/sentence-t5-xxl")
print("file_count", len(files))
for f in files:
    print(f)
PY
  echo

  echo "===== download sentence-transformers/sentence-t5-xxl ====="
  "$PYTHON_BIN" - <<'PY'
import os
from huggingface_hub import snapshot_download

target = "/root/rivermind-data/models/sentence-t5-xxl"
path = snapshot_download(
    repo_id="sentence-transformers/sentence-t5-xxl",
    local_dir=target,
    local_dir_use_symlinks=False,
    resume_download=True,
    max_workers=4,
)
print("downloaded_to", path)
PY
  echo

  echo "===== local model load check ====="
  "$PYTHON_BIN" - <<'PY'
from sentence_transformers import SentenceTransformer
model = SentenceTransformer("/root/rivermind-data/models/sentence-t5-xxl")
print("loaded local sentence-t5-xxl")
print("embedding_dim", model.get_sentence_embedding_dimension())
PY
  echo

  echo "===== cache/model sizes ====="
  du -sh /root/rivermind-data/models/sentence-t5-xxl /root/rivermind-data/cache/huggingface 2>/dev/null || true
} 2>&1 | tee logs/day1_download_sentence_t5.log
