#!/usr/bin/env bash
set -u

cd /root/rivermind-data/RQ-VAE-Recommender || exit 1
mkdir -p logs

export HF_HOME="${HF_HOME:-/root/rivermind-data/cache/huggingface}"
export HF_ENDPOINT="${HF_ENDPOINT:-https://hf-mirror.com}"
export TRANSFORMERS_CACHE="${TRANSFORMERS_CACHE:-/root/rivermind-data/cache/transformers}"
export SENTENCE_TRANSFORMER_MODEL="${SENTENCE_TRANSFORMER_MODEL:-/root/rivermind-data/models/sentence-t5-xxl}"

PYTHON_BIN="${PYTHON_BIN:-/opt/conda/bin/python}"

{
  echo "===== time ====="
  date
  echo

  echo "===== config ====="
  cat configs/decoder_amazon_debug.gin
  echo

  echo "===== model env ====="
  echo "SENTENCE_TRANSFORMER_MODEL=$SENTENCE_TRANSFORMER_MODEL"
  echo "HF_ENDPOINT=$HF_ENDPOINT"
  echo

  echo "===== run decoder debug ====="
  "$PYTHON_BIN" train_decoder.py configs/decoder_amazon_debug.gin
} 2>&1 | tee logs/day1_decoder_debug.log
