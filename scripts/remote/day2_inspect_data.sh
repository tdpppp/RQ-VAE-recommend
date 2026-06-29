#!/usr/bin/env bash
set -euo pipefail

PYTHON_BIN="${PYTHON_BIN:-/opt/conda/bin/python}"
mkdir -p logs

{
  echo "===== day2 inspect data ====="
  date
  echo "python: $PYTHON_BIN"
  echo "pwd: $(pwd)"

  "$PYTHON_BIN" - <<'PY'
import torch

from data.amazon import AmazonReviews

dataset = AmazonReviews(root="dataset/amazon", split="beauty")
data = dataset.data

print("processed_path:", dataset.processed_paths[0])
print("node_types:", data.node_types)
print("edge_types:", data.edge_types)

item_x = data["item"].x
item_text = data["item"].text
item_is_train = data["item"].is_train

print("item_x_shape:", tuple(item_x.shape))
print("item_x_dtype:", item_x.dtype)
print("item_text_count:", len(item_text))
print("item_text_0:", str(item_text[0])[:300])
print("item_train_count:", int(item_is_train.sum().item()))
print("item_eval_count:", int((~item_is_train).sum().item()))

history = data["user", "rated", "item"].history
print("history_splits:", list(history.keys()))

def describe_value(name, value):
    if torch.is_tensor(value):
        print(f"{name}: tensor shape={tuple(value.shape)} dtype={value.dtype}")
        if value.numel() > 0:
            first = value[0]
            print(f"{name}_first:", first.tolist() if hasattr(first, "tolist") else first)
    elif isinstance(value, list):
        print(f"{name}: list len={len(value)}")
        if value:
            print(f"{name}_first_len:", len(value[0]))
            print(f"{name}_first:", value[0][:30])
    else:
        print(f"{name}: {type(value)}")

for split_name, split_data in history.items():
    print(f"===== split: {split_name} =====")
    for key, value in split_data.items():
        describe_value(key, value)
PY
} 2>&1 | tee logs/day2_inspect_data.log
