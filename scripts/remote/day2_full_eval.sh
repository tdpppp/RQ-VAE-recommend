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

  echo "===== full eval checkpoint_999 ====="
  "$PYTHON_BIN" - <<'PY'
import torch
from tqdm import tqdm

from data.processed import ItemData, RecDataset, SeqData
from data.utils import batch_to
from evaluate.metrics import TopKAccumulator
from modules.model import EncoderDecoderRetrievalModel
from modules.tokenizer.semids import SemanticIdTokenizer
from torch.utils.data import DataLoader

device = torch.device("cuda" if torch.cuda.is_available() else "cpu")

dataset_folder = "dataset/amazon"
dataset_split = "beauty"
vae_input_dim = 768
vae_hidden_dims = [512, 256, 128]
vae_embed_dim = 32
vae_n_cat_feats = 0
vae_codebook_size = 256
vae_n_layers = 3
t5_d_model = 384
t5_num_heads = 6
t5_d_ff = 1024
t5_num_layers = 4
top_k_for_generation = 10
batch_size = 128

item_dataset = ItemData(
    root=dataset_folder,
    dataset=RecDataset.AMAZON,
    force_process=False,
    split=dataset_split,
)
eval_dataset = SeqData(
    root=dataset_folder,
    dataset=RecDataset.AMAZON,
    is_train=False,
    subsample=False,
    split=dataset_split,
)
eval_dataloader = DataLoader(eval_dataset, batch_size=batch_size, shuffle=False)

tokenizer = SemanticIdTokenizer(
    input_dim=vae_input_dim,
    hidden_dims=vae_hidden_dims,
    output_dim=vae_embed_dim,
    codebook_size=vae_codebook_size,
    n_layers=vae_n_layers,
    n_cat_feats=vae_n_cat_feats,
    rqvae_weights_path="trained_models/rqvae_amazon_beauty/checkpoint_399999.pt",
).to(device)
tokenizer.precompute_corpus_ids(item_dataset)

codebooks = tokenizer.cached_ids[:, :vae_n_layers].cpu()
model = EncoderDecoderRetrievalModel(
    codebooks=codebooks,
    num_hierarchies=vae_n_layers,
    num_embeddings_per_hierarchy=vae_codebook_size,
    t5_d_model=t5_d_model,
    t5_num_heads=t5_num_heads,
    t5_d_ff=t5_d_ff,
    t5_num_layers=t5_num_layers,
    top_k_for_generation=top_k_for_generation,
    should_add_sep_token=True,
).to(device)
model = torch.compile(model)

checkpoint = torch.load(
    "out/decoder/amazon_debug/checkpoint_999.pt",
    map_location=device,
    weights_only=False,
)
model.load_state_dict(checkpoint["model"])
model.eval()

acc = TopKAccumulator(ks=[1, 5, 10])
num_batches = 0
num_examples = 0
with torch.no_grad():
    for batch in tqdm(eval_dataloader, desc="full_eval"):
        batch = batch_to(batch, device)
        tokenized = tokenizer(batch)
        generated = model.generate_next_sem_id(tokenized, top_k=True, temperature=1)
        actual = tokenized.sem_ids_fut[:, :vae_n_layers]
        acc.accumulate(actual=actual, top_k=generated.sem_ids)
        num_batches += 1
        num_examples += actual.size(0)

metrics = acc.reduce()
print("num_batches", num_batches)
print("num_examples", num_examples)
print("metrics", metrics)
print("full_eval_ok")
PY
} 2>&1 | tee logs/day2_full_eval.log
