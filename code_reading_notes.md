# RQ-VAE-Recommender 源码阅读笔记

## Day 2：数据链路

### 今日目标

今天读的是数据链路，不读模型细节。目标是弄清楚 Amazon Beauty 原始数据如何变成两类训练数据：一类是给 RQ-VAE 用的 item embedding 数据，另一类是给 decoder 用的用户历史序列数据。读完这一部分后，要能解释清楚“用户历史 item 序列”和“item 文本 embedding”分别从哪里来、保存在哪里、进入哪个训练入口。

当前结论是：`data/amazon.py` 负责把 Amazon raw 文件处理成 PyG 的 `HeteroData`；`data/processed.py` 把这个 `HeteroData` 包装成 PyTorch `Dataset`，分别暴露 `ItemData` 和 `SeqData`；`data/preprocessing.py` 提供通用预处理工具，其中最关键的是文本 embedding 编码和 dataframe 到 tensor/list 的转换。

### 数据链路总览

Amazon Beauty 的数据入口由 gin 配置控制，例如 `configs/decoder_amazon_debug.gin` 里写的是 `train.dataset=%data.processed.RecDataset.AMAZON` 和 `train.dataset_split="beauty"`。训练入口不会直接读取 raw 文件，而是先通过 `data.processed.RecDataset.AMAZON` 找到 `AmazonReviews`，再由 `AmazonReviews` 生成或加载 `dataset/amazon/processed/data_beauty.pt`。

完整链路可以概括为：`sequential_data.txt` 提供每个用户按时间排序的 item 序列，`datamaps.json` 提供原始 ASIN 到内部 item id 的映射，`meta.json.gz` 提供 item 的 title、brand、categories、price 等文本信息。处理后，用户序列保存到 `data["user", "rated", "item"].history`，item embedding 保存到 `data["item"].x`，item 文本保存到 `data["item"].text`，item 训练/评估划分保存到 `data["item"].is_train`。

### 文件一：`data/amazon.py`

`data/amazon.py` 是 Amazon Reviews 数据集的原始处理文件。它定义了 `AmazonReviews`，继承自 PyG 的 `InMemoryDataset` 和项目自己的 `PreprocessingMixin`。这个文件的职责不是给模型直接产出 batch，而是把 raw 数据统一加工成一个 `HeteroData` 对象，并保存为 `data_beauty.pt` 这类 processed 文件。

关键代码位置是 `AmazonReviews.process()`，大致在 `data/amazon.py` 第 99 到 158 行。这个函数先读取 `datamaps.json`，然后调用 `train_test_split()` 构造用户历史，最后读取 `meta.json.gz` 生成 item 文本，并通过 `_encode_text_feature()` 编码成 embedding。

`train_test_split()` 的逻辑在第 65 到 97 行。它逐行读取 `sequential_data.txt`，每一行可以理解为一个用户的交互序列：第一个数字是 `userId`，后面的数字是这个用户按顺序交互过的 item id。项目会把 item id 做一次 `x - 1` 的重映射，把原始从 1 开始的 id 改成从 0 开始，这样后面才能直接用作 tensor index。

训练、验证、测试的切分方式需要特别注意。训练集使用 `items[:-2]` 作为历史序列，用倒数第二个 item `items[-2]` 作为目标；eval 也预测倒数第二个 item，但历史只取它之前最多 `max_seq_len` 个 item；test 预测最后一个 item `items[-1]`，历史取它之前最多 `max_seq_len` 个 item。也就是说，这个项目把每个用户序列末尾两个 item 留出来，分别服务于 eval 和 test。

item 文本特征构造在第 112 到 152 行。项目先用 `datamaps.json` 里的 `item2id` 把 ASIN 对齐到内部 item id，再读取 `meta.json.gz`，按内部 id 排序，最后拼出形如 `Title: ...; Brand: ...; Categories: ...; Price: ...;` 的文本。这个文本会传给 sentence-transformers，输出的 tensor 存到 `data["item"].x`。

这里有一个工程细节：`data["item"].is_train` 不是按用户行为时间切的，而是对 item 随机切分，约 95% item 用于 RQ-VAE 训练，5% item 用于 RQ-VAE eval。这个划分服务的是 item embedding 的重构/量化训练，不是 decoder 的用户序列 train/test 划分。

### 文件二：`data/preprocessing.py`

`data/preprocessing.py` 提供通用预处理工具。Amazon 链路里最重要的两个函数是 `_encode_text_feature()` 和 `_df_to_tensor_dict()`。

`_encode_text_feature()` 在第 41 到 55 行。它默认加载 `sentence-transformers/sentence-t5-xxl`，并用 `model.encode()` 把 item 文本变成 embedding。我们已经修改过这里：如果环境变量 `SENTENCE_TRANSFORMER_MODEL` 存在，就优先从这个路径加载模型。远程服务器上的实际路径是 `/root/rivermind-data/models/sentence-t5-xxl`，这样可以避免反复访问 HuggingFace。

`_df_to_tensor_dict()` 在第 63 到 80 行。它负责把 Polars dataframe 转成后续 `Dataset` 使用的数据结构。如果某个字段每条样本长度都一样，它会转成 tensor；如果长度不一样，例如训练集的用户历史序列，它会保留成 Python list。这个设计解释了为什么 `SeqData` 后面还需要自己做 padding 或 subsample。

`_generate_user_history()` 主要给 MovieLens 这类带 timestamp 的数据使用。Amazon Beauty 当前走的是 `data/amazon.py` 里的 `train_test_split()`，不是这个函数。读代码时不要把 MovieLens 的时间窗口逻辑误认为 Amazon 的逻辑。

### 文件三：`data/processed.py`

`data/processed.py` 是模型训练真正接触到的数据包装层。它定义了 `RecDataset`、`ItemData` 和 `SeqData`。其中 `RecDataset.AMAZON` 会映射到 `AmazonReviews`，Amazon 的最大序列长度设为 20。

`ItemData` 在第 39 到 86 行，主要给 RQ-VAE 和 semantic id tokenizer 使用。它读取 `raw_data.data["item"]["x"]` 和 `raw_data.data["item"]["text"]`，按照 `train`、`eval` 或 `all` 过滤 item。`__getitem__()` 返回的是 `SeqBatch`，但这里的 `SeqBatch` 只是为了复用统一接口：`ids` 是 item id，`x` 是 item embedding，`user_ids` 和 `ids_fut` 这类字段在 item-only 任务里没有真实含义，所以用 -1 填充。

`SeqData` 在第 89 到 169 行，主要给 decoder 使用。它读取 `raw_data.data[("user", "rated", "item")]["history"]` 中的用户序列。训练时如果 `subsample=True`，它会从完整训练序列里随机截取一个连续片段，片段最后一个 item 作为目标，前面的 item 作为历史；评估/测试时不做随机截取，而是使用固定的 test 历史和目标。

`SeqData.__getitem__()` 返回的 `SeqBatch` 是后续 tokenizer 和 decoder 的关键输入。字段含义如下：

| 字段 | 含义 | 典型形状 |
|---|---|---|
| `user_ids` | 当前样本对应的用户 id | 单个 id 或 `[B, 1]` |
| `ids` | 历史 item id 序列，padding 位置是 -1 | `[max_seq_len]` 或 `[B, max_seq_len]` |
| `ids_fut` | 要预测的下一个 item id | `[1]` 或 `[B, 1]` |
| `x` | 历史 item 对应的文本 embedding | `[max_seq_len, 768]` 或 `[B, max_seq_len, 768]` |
| `x_fut` | 目标 item 对应的文本 embedding | `[1, 768]` 或 `[B, 1, 768]` |
| `seq_mask` | 哪些历史位置是真实 item，哪些是 padding | `[max_seq_len]` 或 `[B, max_seq_len]` |

这里的 `x = self.item_data[item_ids, :768]` 有一个容易忽略的点：item embedding 是用文本模型生成的，后续只取前 768 维作为 RQ-VAE 输入。padding 的 item id 是 -1，但代码在取 embedding 后会把 `item_ids == -1` 的位置重新置为 -1，避免负索引误取最后一个 item 的 embedding。

### 与 RQ-VAE 和 decoder 的关系

RQ-VAE 训练入口 `train_rqvae.py` 使用的是 `ItemData`。它关心的是 item embedding 本身，也就是把 `data["item"].x` 输入 RQ-VAE，学习如何把连续向量量化成 codebook id。这个阶段不关心用户历史序列。

decoder 训练入口 `train_decoder.py` 同时使用 `ItemData` 和 `SeqData`。`ItemData(train_test_split="all")` 用于 `SemanticIdTokenizer.precompute_corpus_ids()`，提前为所有 item 计算 semantic ID；`SeqData` 则提供用户历史 item id 和未来目标 item id。之后 tokenizer 会把 `ids` 和 `ids_fut` 查表变成 semantic ID 序列，decoder 学的是根据用户历史 semantic ID 生成下一个 item 的 semantic ID。

因此，这个项目的数据链路有一个核心分层：`AmazonReviews` 负责离线数据处理，`ItemData/SeqData` 负责训练时取样，`SemanticIdTokenizer` 负责把 item id 映射为 semantic ID，最终 `EncoderDecoderRetrievalModel` 才进入生成式推荐建模。

### 今天的检查脚本

为了下次开远程服务器后快速确认 processed 数据结构，我新增了 `scripts/remote/day2_inspect_data.sh`。运行方式：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\dp3.ps1 inspect-data
```

这个脚本不会训练模型，只会加载 `dataset/amazon/processed/data_beauty.pt`，打印 item embedding 形状、文本样例、item train/eval 数量，以及 train/eval/test 三个用户序列 split 的字段和首条样本。输出会保存到远程和本地的 `logs/day2_inspect_data.log`。

本次已经在远程 DP3 上实际跑过一次，运行环境是无卡启动，但这一步只读数据、用 CPU 加载 tensor，不需要 GPU。检查结果如下：

| 项目 | 结果 |
|---|---|
| processed 文件 | `dataset/amazon/processed/data_beauty.pt` |
| item 数量 | 12,101 |
| item embedding 形状 | `(12101, 768)` |
| item embedding dtype | `torch.float32` |
| RQ-VAE item train 数量 | 11,500 |
| RQ-VAE item eval 数量 | 601 |
| 用户序列 split | `train`、`eval`、`test` |
| 每个 split 样本数 | 22,363 |

首条样本可以帮助理解切分逻辑。train split 中，历史 item 是 `[0, 1, 2]`，目标 item 是 `[3]`；eval split 中，历史 item 是 `[0, 1, 2, -1, ...]`，目标 item 仍然是 `[3]`；test split 中，历史 item 是 `[0, 1, 2, 3, -1, ...]`，目标 item 是 `[4]`。这和源码里的逻辑一致：eval 预测倒数第二个 item，test 预测最后一个 item。

item 文本样例也验证了 `data/amazon.py` 中的文本拼接逻辑，例如首个 item 被拼成了包含 `Title`、`Brand`、`Categories`、`Price` 的句子，然后再编码成 768 维 embedding。

### 当前阶段小结

数据链路的关键不是“Amazon 数据被读进来了”这么简单，而是它被拆成了两条路径：item 文本路径服务于 RQ-VAE semantic ID 学习，用户序列路径服务于 decoder 预测下一个 item。后面读 RQ-VAE 时，要沿着 `ItemData.x -> RqVae.get_semantic_ids()` 这条线走；读 decoder 时，要沿着 `SeqData.ids -> SemanticIdTokenizer.cached_ids -> TokenizedSeqBatch.sem_ids` 这条线走。
