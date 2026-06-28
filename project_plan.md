# RQ-VAE-Recommender 8 天复现与源码阅读规划

## 当前阶段判断

截至当前，原计划中第 1 天和第 2 天的“跑通 decoder debug 训练与 full eval”已经提前完成。远程 DP3 环境可用，Amazon Beauty 数据已处理，`sentence-t5-xxl` 已下载到远程数据盘，已有 RQ-VAE checkpoint 可以加载，decoder 已完成 1000 steps debug 训练，并且基于 `checkpoint_999.pt` 跑出了 full eval 指标。

因此后续计划不再重复花一天验证训练链路，而是从“源码阅读 + 结果解释 + 小实验”推进。当前主线目标是：把这个项目整理成一个可以在面试中讲清楚的 RQ-VAE semantic ID / generative retrieval 复现项目，而不是只停留在“我把代码跑通了”。

## 最终目标

最终要交付四类材料。第一类是可复现材料，包括 `reproduce_log.md`、debug 配置、远程运行脚本、eval 指标记录和 GitHub stage tag，证明项目可以从数据处理走到 decoder 训练和评估。第二类是源码阅读材料，重点讲清楚数据如何从 Amazon 原始文件变成用户序列和 item embedding，RQ-VAE 如何把 item embedding 量化为 semantic ID，decoder 如何基于用户历史生成下一个 item 的 semantic ID。第三类是分析实验材料，至少做一份 semantic ID / codebook 分布分析，解释 code 使用率、semantic ID 重复、热门 code 占比等现象可能如何影响召回。第四类是面试表达材料，包括 `project_summary.md`、简历 bullet 和 3 到 5 分钟项目讲解稿。

面试中的合理表述应该是：这个项目复现并分析了 RQ-VAE semantic ID 在生成式推荐中的主链路，基于 Amazon Beauty 数据完成了数据处理、已有 RQ-VAE checkpoint 加载、decoder debug 训练、full eval 以及 codebook 分析。不要表述成“完整复现论文所有正式指标”，除非后面确实跑了足够长的训练并做了严格对比。

## 第 2 天详细任务：数据链路源码阅读

第 2 天的目标是读懂数据链路，而不是继续调环境。今天结束时，你应该能回答三个问题：原始 Amazon 数据里有什么字段；项目如何把用户行为变成训练样本；item 文本如何变成 RQ-VAE 需要的 embedding。

建议按下面顺序做：

1. 先建立代码阅读笔记 `code_reading_notes.md`。笔记不要写成源码翻译，而是固定记录每个文件的“输入、输出、核心函数、关键数据结构、和推荐任务的关系”。今天只写数据链路部分。

2. 阅读 `data/amazon.py`。重点看它如何定义 Amazon 数据集、如何读取 raw 数据、如何区分用户序列和 item 信息。读完后要能写清楚：一个用户样本大概长什么样，一个 item 样本大概长什么样，Beauty 数据集在项目里对应哪个 dataset key。

3. 阅读 `data/processed.py`。重点看处理后的数据对象长什么样，训练时 DataLoader 取出的 batch 包含哪些字段。这里要特别关注用户历史序列、目标 item、序列长度、padding / truncation 是否存在，以及这些字段后面如何进入 tokenizer 或 decoder。

4. 阅读 `data/preprocessing.py`。重点看 item text feature 如何构造，`SentenceTransformer` 在哪里被调用，embedding 生成后保存到哪里。这里还要记录我们已经加过的改动：通过 `SENTENCE_TRANSFORMER_MODEL` 指定远程本地模型路径，避免每次从 HuggingFace 下载。

5. 做一次轻量验证。不要重新训练，只需要用 Python 加载 `dataset/amazon/processed/data_beauty.pt`，打印数据对象的关键字段、样本数量、一个用户样本、一个 item embedding 的 shape。这个验证可以在远程执行，结果写入 `code_reading_notes.md`。

6. 当天产出必须包括：`code_reading_notes.md` 的数据链路部分、1 段“Amazon Beauty 数据如何进入推荐模型”的中文解释、以及一次轻量数据检查输出。可选产出是补一个 `scripts/remote/day2_inspect_data.sh`，后续忘了数据结构时可以直接重跑。

## 更新后的 8 天总体路线

第 1 天已经完成：环境、数据、模型下载、decoder debug 训练、full eval、问题记录和 GitHub 阶段快照。

第 2 天做数据链路源码阅读，产出 `code_reading_notes.md` 的数据部分。重点文件是 `data/amazon.py`、`data/processed.py`、`data/preprocessing.py`，目标是能讲清楚原始数据、用户序列、item 文本、item embedding 之间的关系。

第 3 天读 RQ-VAE 和 semantic ID 链路。重点文件是 `train_rqvae.py`、`modules/rqvae.py`、`modules/quantize.py` 或 codebook 相关模块、`modules/tokenizer/semids.py`。目标是画清楚 item embedding → residual quantization → codebook index → semantic ID 的流程。

第 4 天读 decoder 训练链路。重点文件是 `train_decoder.py`、`modules/model.py`、`configs/decoder_amazon.gin`、`configs/decoder_amazon_debug.gin`。目标是理解 decoder 的输入是什么、标签是什么、loss 如何计算、为什么它是在生成 semantic ID 而不是直接分类 item id。

第 5 天读 evaluation 链路并整理完整 pipeline。重点看 `evaluate/`、`train_decoder.py` 里的 eval 调用、`generate_next_sem_id`。目标是能解释 h@1、h@5、h@10 的计算逻辑，以及当前 debug 指标为什么只能证明链路可用，不能代表正式性能。

第 6 天写 semantic ID / codebook 分析脚本。目标是基于已有 RQ-VAE checkpoint 统计 semantic ID 的唯一数量、重复率、每层 code 使用率、热门 code 占比、低频 code 占比等。产出建议为 `analysis/analyze_semantic_ids.py` 和 `results/codebook_analysis.csv`。

第 7 天做一个小实验。优先比较已有 RQ-VAE checkpoint 或不同 decoder 训练步数对 eval 指标的影响；如果时间或费用受限，就只做 codebook 分布与 debug eval 结果的关联分析。目标是有一张结果表和一段结论，而不是追求大规模训练。

第 8 天整理最终材料。产出 `project_summary.md`、简历 bullet、面试讲稿、最终 GitHub tag。目标是能在 3 到 5 分钟内讲清楚项目背景、技术路线、你实际做了什么、遇到的问题、结果和下一步改进。

## 当前保留脚本说明

当前只保留后续仍可能复用的脚本：`scripts/dp3.ps1` 作为本地统一入口；`scripts/sync_to_dp3.ps1` 和 `scripts/sync_from_dp3.ps1` 负责本地与远程同步；`scripts/remote/day1_status.sh` 用于远程状态检查；`scripts/remote/day1_download_sentence_t5.sh` 用于重建环境时重新下载文本 embedding 模型；`scripts/remote/day1_run_decoder_debug.sh` 用于重跑 debug 训练；`scripts/remote/day2_eval_smoke.sh` 和 `scripts/remote/day2_full_eval.sh` 用于快速评估和完整评估。

已经删除的脚本是一次性修环境脚本，包括安装依赖、修 numpy、修 transformers、清理坏包等。它们对应的问题已经记录在 `reproduce_log.md`，不需要长期放在仓库脚本目录里。
