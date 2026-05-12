# Known Issues

已知设计缺陷 / 等待修复的问题。这些**不会阻塞日常使用**，但值得知道。

## 跨天调度死角

**症状**：昨天的"写作中"或"发布失败"记录，今天的 `wewrite-execute` 不会自动捡起。

**根因**：`wewrite-base/SKILL.md` Step B.0 筛选条件是「计划日期 == 今天」。前一天没写完的记录在今天的 query 里看不到。

**Workaround**：
- 手动把昨天残留记录的「计划日期」改成今天 → execute 会捡起
- 或直接调用 wewrite-republish（适用于 markdown 已生成的情况）

**修复 plan**：单独 issue 跟踪，要么把筛选改成"近 3 天"，要么 morning 跑时主动把昨天残留 reset 到今天。**不在本仓库初始迁移范围**——业务语义改动混进机械迁移会模糊故障源。

## 同 media_id 风险（单条模式）

**症状**：LLM agent 跑「单条模式」时，如果发现 `history.yaml` 已有同 topic_keywords 或同标题的近期记录，可能自作主张「复用」前一篇产物，回写 base 时把前一篇的 media_id 当成自己的。

**症状识别**：飞书 Base 中两条 plan 记录 media_id 完全相同 + winson/zhaojie 的 output 目录只有 1 个 markdown 而不是 2 个。

**Workaround**：补写时用强 prompt 明确「禁止读取/复用 NO.X 的产物 / 必须独立 LLM 调用」+ 指定不同维度组合。

**修复 plan**：在 wewrite-base SKILL B.3 加 contract「禁止 short-circuit / 强制独立产物」。

## Claude Code skill 加载需要重启

`~/.claude/skills/` 下加 symlink 后，已运行的 Claude Code session **不会**重新扫描 skill 列表。

**Workaround**：迁移后开新的 Claude Code session 测试 `/wewrite-base`。

## Macos 睡眠 + launchd

Mac 睡眠期间 launchd 不触发。醒后会补一次（同一天内）。跨天醒不会补。

**Workaround**：晚上不要让 Mac 睡眠时关掉 wifi/网络。
