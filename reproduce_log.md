# RQ-VAE-Recommender 复现日志

## Day 1：远程环境配置、数据处理、decoder debug 跑通

### 今日目标

今天的目标不是跑正式实验结果，而是先验证 Amazon Beauty 数据集上的主链路能不能跑通。具体来说，要确认这几件事：远程 GPU 环境可用，Amazon 数据能处理，已有 RQ-VAE checkpoint 能加载，decoder 能训练，最后能做一次生成式评估。

### 机器和环境

- 平台：AutoDL / 远程 SSH 主机 DP3
- 远程项目路径：`/root/rivermind-data/RQ-VAE-Recommender`
- GPU：NVIDIA GeForce RTX 4090 24GB
- Python：3.10.13，路径为 `/opt/conda/bin/python`
- PyTorch：`torch 2.1.0 + CUDA 12.1`
- 关键依赖版本：

```text
numpy 1.24.3
pandas 1.5.3
transformers 4.44.2
sentence_transformers 3.3.1
torch_geometric 2.6.1
```

### 当前用到的模型和数据

本次没有重新训练 RQ-VAE，而是使用仓库已有的 Amazon Beauty RQ-VAE checkpoint：

```text
trained_models/rqvae_amazon_beauty/checkpoint_399999.pt
```

Amazon 数据已经准备好，远程路径为：

```text
dataset/amazon/raw/
dataset/amazon/processed/data_beauty.pt
```

文本 embedding 模型 `sentence-transformers/sentence-t5-xxl` 已经下载到远程数据盘：

```text
/root/rivermind-data/models/sentence-t5-xxl
```

### 今天完成了什么

今天已经完成了端到端 debug 链路。流程是：先处理 Amazon Beauty 数据，使用 `sentence-t5-xxl` 生成 item embedding；然后加载已有 RQ-VAE checkpoint，把 item 映射成 semantic ID；接着训练 decoder 1000 steps；最后基于保存的 decoder checkpoint 做了一次 full eval。

decoder debug 训练已经完整跑完：

```text
1000 / 1000 steps
```

训练输出 checkpoint：

```text
out/decoder/amazon_debug/checkpoint_999.pt
```

这说明数据处理、RQ-VAE 加载、decoder 训练这条主链路已经跑通。

### 当前 full eval 结果

当前 full eval 是基于 `checkpoint_999.pt` 跑的。注意：这个 checkpoint 只训练了 1000 steps，所以它是 debug 结果，不是正式复现实验结果。

结果如下：

```text
评估样本数：22363
h@1  = 0.02262666010821446
h@5  = 0.045119170057684566
h@10 = 0.05459911460895229
```

这里的 `h@K` 可以理解为 Hit@K。比如 `h@10=0.0546` 表示：模型生成 top-10 个候选 semantic ID 时，真实下一个 item 的 semantic ID 出现在候选里的比例约为 5.46%。

full eval 日志在本地：

```text
logs/day2_full_eval.log
```

远程对应路径：

```text
/root/rivermind-data/RQ-VAE-Recommender/logs/day2_full_eval.log
```

### 今天遇到的问题和解决方式

| 问题 | 原因 | 解决方式 | 当前结果 |
|---|---|---|---|
| `pip install -r requirements.txt` 报 `No space left on device` | 原始依赖里写了 `torch>=2.5.1`，pip 试图重新下载大体积 torch/CUDA 包，占满系统盘 | 保留镜像自带的 `torch 2.1.0 + CUDA 12.1`，只补装缺失依赖 | 环境可用 |
| numpy / pandas 导入失败 | pip 安装中断后留下了损坏的 numpy、pytz 目录 | 清理坏包目录，重新安装 `numpy==1.24.3`、`pandas==1.5.3` 等版本 | Python 依赖恢复正常 |
| transformers 与 torch 不兼容 | 最新 transformers 使用了 torch 2.1 不支持的接口 | 固定为 `transformers==4.44.2` | 项目 import 正常 |
| 远程无法下载 Google Drive 数据 | 远程服务器不能访问 Google Drive | 本地下载 `P5_data.zip`，再上传到远程并解压 | Amazon raw 数据已可用 |
| 远程无法访问官方 HuggingFace | 远程不能直连 `huggingface.co` | 使用 `HF_ENDPOINT=https://hf-mirror.com`，把 `sentence-t5-xxl` 下载到远程数据盘 | 文本 embedding 模型已可本地加载 |
| full eval 一开始报 cache 相关错误 | transformers 的 cache API 与项目 generation 写法不完全兼容 | 在 `modules/model.py` 的 generation 阶段禁用 decoder KV cache | full eval 已跑通 |

### 代码和配置改动

新增了 debug 配置：

```text
configs/decoder_amazon_debug.gin
```

这个配置用于第一天低成本跑通链路，主要特点是：

```text
iterations=1000
batch_size=128
wandb_logging=False
full_eval_every=2000
partial_eval_every=2000
```

修改了 `data/preprocessing.py`，让项目可以通过环境变量指定本地 sentence-transformers 模型路径：

```text
SENTENCE_TRANSFORMER_MODEL=/root/rivermind-data/models/sentence-t5-xxl
```

修改了 `modules/model.py`，在 generation 阶段禁用 decoder KV cache。这个改动只影响评估/生成，不影响训练；因为 semantic ID 只有 3 层，生成深度很短，所以速度影响很小，但可以避免 transformers cache API 兼容问题。

新增了本地控制远程的脚本：

```text
scripts/dp3.ps1
scripts/remote/*.sh
```

这些脚本的作用是：Codex 仍然在本地运行，通过 SSH 控制远程服务器，读取日志、查看 GPU、运行训练和评估脚本。远程服务器不需要安装或运行 Codex。

### 当前结论

当前结论是：第一天复现目标已经完成。项目主链路已经跑通，远程环境可用，Amazon Beauty 数据处理完成，decoder debug 训练完成，并且 full eval 已经能正常跑出指标。

但当前指标只是 debug 指标，因为训练只跑了 1000 steps。它不能作为正式复现实验结果，只能证明流程可用。

### 下一步计划

下一步进入第二阶段：源码阅读和结果整理。建议先做三件事：

1. 整理 `project_summary.md` 初稿，把项目背景、两阶段 pipeline、今天的复现结果写清楚。
2. 阅读数据链路：`data/amazon.py`、`data/processed.py`、`data/preprocessing.py`，搞清楚 Amazon 数据如何变成训练样本。
3. 阅读 RQ-VAE 和 semantic ID 链路：`train_rqvae.py`、`modules/rqvae.py`、`modules/tokenizer/semids.py`，搞清楚 item embedding 如何变成 semantic ID。

如果后续要跑更正式的结果，可以把 decoder 训练从 1000 steps 提高到 5000 或 10000 steps，再重新跑 full eval，对比 h@1、h@5、h@10 是否提升。
