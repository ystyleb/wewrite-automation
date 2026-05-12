# Architecture

wewrite-automation 是 [wewrite](https://github.com/oaker-io/wewrite) 主项目的**外围调度 + 飞书集成层**。

## 三层调用

```
┌──────────────────────────────────────────────────────┐
│  launchd (macOS)                                     │
│  07:28 / 10:00 / 11:00 / 21:00 定时触发              │
└────────────────┬─────────────────────────────────────┘
                 │
┌────────────────▼─────────────────────────────────────┐
│  integrations/lifeos/bin/wewrite-*                    │
│  bash 脚本 wrapper:                                   │
│   - 加载 .env (fail-fast)                             │
│   - source feishu_config.sh (注入飞书 token)         │
│   - 调 claude -p 跑 wewrite-base skill               │
└────────────────┬─────────────────────────────────────┘
                 │
┌────────────────▼─────────────────────────────────────┐
│  skills/wewrite-base/SKILL.md (Claude Code skill)    │
│   - Op1 (晨间选题入库)                                 │
│   - Op2 (审核同步 + 写作执行 / Step A 排期 + Step B 写作) │
│   - Op3 (数据复盘同步)                                 │
│  内部用 lark-cli 读写飞书 Base + 调 wewrite 主项目     │
└────────────────┬─────────────────────────────────────┘
                 │
┌────────────────▼─────────────────────────────────────┐
│  wewrite (oaker-io/wewrite) - 不在本仓库              │
│  实际写作 + 推送公众号草稿                              │
└──────────────────────────────────────────────────────┘
```

## 每日时间线

```
07:28  morning   ── 抓热点 → 写入"选题候选区"
       ↓
       人工审核（飞书 Base 改"候选 → 已采纳"）
       ↓
10:00  execute   ── Phase 1 排期 → Phase 2 写作 → Phase 3 汇总
       ├ Phase 1: 候选区已采纳 → 写作计划"待写"
       ├ Phase 2: 串行写作（每篇独立 claude -p / opus 4.7）
       └ Phase 3: 汇总 Bot 通知
       ↓
11:00  execute-retry ── 同 10:00（处理 10 点没采纳的选题）
       ↓
21:00  sync-stats ── 拉公众号数据回写"文章总览"
```

## 三个 skill 的职责

| Skill | 触发 | 职责 |
|---|---|---|
| `wewrite-base` | `/wewrite-base` 或被 bash 调度 | 飞书 Base 桥接（读写选题候选区、今日写作计划、文章总览）|
| `wewrite-republish` | 文章已生成但推送失败时手动调 | 跳过 LLM 直接 publish（IP 白名单更新后批量补救）|
| `wewrite`（不在本仓库）| `/wewrite` 或被调度 | 主写作管道（热点抓取 → 选题 → 写作 → 推送）|

## 状态机：今日写作计划

```
   待写 ──→ 写作中 ──→ 已推送草稿 ✓
              │
              └─(失败/中断)──→ 发布失败 ──┬─(重试次数 < 3, 下次排期 reset)──→ 待写
                                           │
                                           └─(重试次数 ≥ 3)──→ 熔断 → 等人工 + /wewrite-republish
```

**中断恢复**完全靠状态字段，不需要 reaper / 心跳 / 超时阈值。详见 `circuit-breaker.md`。

## 配置流动

```
~/.config/wewrite-automation/config.yaml
         │
         ▼ (yq 加载 + null 校验)
skills/wewrite-base/scripts/feishu_config.sh
         │
         ▼ (source 注入)
$WEWRITE_BASE_TOKEN / $WEWRITE_TBL_* / $WEWRITE_USER_OPEN_ID
         │
         ▼ (bash 脚本 + claude 子进程都能用)
lark-cli base +record-list --base-token "$WEWRITE_BASE_TOKEN" ...
```
