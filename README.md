# wewrite-automation

> [wewrite](https://github.com/oaker-io/wewrite) 的飞书多维表格桥接 + 微信公众号发文自动化。每天定时跑「晨间选题入库 → 写作执行 → 数据复盘」。

## 这是什么

[wewrite](https://github.com/oaker-io/wewrite) 是公众号文章全流程 AI Skill（热点抓取 → 选题 → 写作 → 推送草稿）。本项目是 wewrite 的**外围自动化层**：

- **`skills/wewrite-base/`** — 飞书多维表格桥接 skill。把 wewrite 的输入（选题候选）和输出（推送结果、数据复盘）落到飞书 Base，提供"选题看板"。
- **`skills/wewrite-republish/`** — 重推送 skill。文章已生成但推送失败时（IP 白名单错配 / token 过期 / 网络故障）跳过 LLM 直接重推送。
- **`integrations/lifeos/`** — macOS launchd + bash 调度层，把上面两个 skill 串成每日定时任务。

## 与 wewrite 主项目的关系

```
wewrite (oaker-io/wewrite)           ← 写作核心，开源
    ↑ 调用
wewrite-base / wewrite-republish     ← 本项目 skills/，飞书集成
    ↑ 调度
integrations/lifeos/                  ← 本项目，macOS 自动化
```

本项目**不修改** wewrite 主项目，**依赖** wewrite >= 1.3.4（见 `REQUIRES.txt`）。

## 快速开始

```bash
# 1. clone 仓库
git clone https://github.com/ystyleb/wewrite-automation.git
cd wewrite-automation

# 2. 装依赖
brew install yq gitleaks   # yq 必装，gitleaks 推荐

# 3. 配置飞书 Base（参考 docs/setup-feishu-base.md）
cp skills/wewrite-base/config.example.yaml ~/.config/wewrite-automation/config.yaml
# 编辑 config.yaml 填入飞书 base_token 和 table_id

# 4. 符号链接到 ~/.claude/skills/
ln -s "$PWD/skills/wewrite-base" ~/.claude/skills/wewrite-base
ln -s "$PWD/skills/wewrite-republish" ~/.claude/skills/wewrite-republish

# 5. 装 launchd 定时任务（macOS only）
cd integrations/lifeos
./install.sh
```

## 定时调度（默认）

| 时间 | 任务 | 说明 |
|---|---|---|
| 07:28 | morning | 热点抓取 → 选题入库到飞书 Base |
| 10:00 | execute | 扫候选区已采纳 → 调用 wewrite 写作 → 推送草稿 |
| 11:00 | execute-retry | 重试（处理 10:00 还没采纳的选题） |
| 21:00 | sync-stats | 拉文章数据 → 回写飞书"文章总览" |

详见 `docs/setup-launchd.md`。

## 兼容性

- **macOS only**（launchd 是 macOS 调度系统）。Linux/Windows 用户可参考 `integrations/n8n/`（未来扩展）
- **wewrite >= 1.3.4**
- **yq v4+**（mikefarah/yq）
- **python3 3.8+**

## 安全

所有飞书 Base token / table id / user_open_id 通过 `config.yaml` 加载，**不进 git**。CI 强制跑 secret scan（`.github/workflows/secret-scan.yml`）。

## License

MIT — see [LICENSE](./LICENSE).
