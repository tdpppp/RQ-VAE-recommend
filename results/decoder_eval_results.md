# Decoder Eval Results

## Amazon Beauty debug run

本文件记录当前阶段的轻量评估结果，完整运行日志保存在本地 `logs/`，不提交到 Git。

### 配置

- 数据集：Amazon Beauty
- RQ-VAE checkpoint：`trained_models/rqvae_amazon_beauty/checkpoint_399999.pt`
- Decoder checkpoint：`out/decoder/amazon_debug/checkpoint_999.pt`
- 训练步数：1000 steps
- Batch size：128
- 评估样本数：22,363
- 说明：这是 debug 版端到端验证结果，不是正式复现实验结果。

### Full eval 指标

| Metric | Value |
|---|---:|
| h@1 | 0.02262666010821446 |
| h@5 | 0.045119170057684566 |
| h@10 | 0.05459911460895229 |

### 结论

当前结果证明 Amazon Beauty 数据处理、RQ-VAE semantic ID 生成、decoder 训练和生成式 full eval 链路已经跑通。后续正式实验应提高训练步数，例如 5000 或 10000 steps，再重新评估并对比指标。
