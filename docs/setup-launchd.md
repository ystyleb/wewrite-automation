# Setup: macOS launchd 定时任务

## 默认时间表

| 时间 | 任务 | 说明 |
|---|---|---|
| 07:28 | wewrite-morning | 抓取 TOP 30 热点 + 选题入库 |
| 10:00 | wewrite-execute | 扫候选区已采纳 → 写作 → 推送草稿 |
| 11:00 | wewrite-execute-retry | 重试（处理 10:00 还没采纳的选题）|
| 21:00 | wewrite-sync-stats | 拉文章数据回写飞书"文章总览" |

如需修改时间，编辑对应的 `integrations/lifeos/launchd/com.wewrite.*.plist.tmpl`。

## 安装

```bash
cd integrations/lifeos
./install.sh          # 交互式
./install.sh --yes    # 自动模式
```

install.sh 会：
1. **Staging**：把 plist 模板替换占位符 → plistlib 解析验证 → plutil lint
2. **Switch**：bootout 旧的 `com.lifeos.wewrite.*`（如有），安装 bin 脚本，bootstrap 新的 `com.wewrite.*`
3. **Verify**：`launchctl print` 验证每个新 label 加载成功
4. **失败时**：trap ERR 自动 rollback 到 install 前状态

## 验证

```bash
./verify.sh
```

6 项检查：lark-cli auth、SKILL symlink、launchd 4 个任务、bin 脚本可执行、TCC 权限错误日志。

## 卸载

```bash
./uninstall.sh
```

会 bootout 全部 com.wewrite.* + 删 bin 脚本。**不删 .env**（保留本机配置）。

## 故障排查

### `Operation not permitted`

launchd 路径变了，macOS Full Disk Access 需要重新授权：
1. 系统设置 → 隐私与安全性 → 完全磁盘访问权限
2. 加 `/bin/bash`（如果运行的是 shell 脚本）

### `com.wewrite.X service is busy or failed`

```bash
launchctl print gui/$(id -u)/com.wewrite.execute   # 看 last exit status
tail ~/.local/log/wewrite-automation/launchd-execute.log
```

### 时间到了没触发

```bash
# 看 launchd 的下次触发时间
launchctl print gui/$(id -u)/com.wewrite.morning | grep "next run"

# Mac 睡眠时 launchd 不触发；醒后会补一次
```

## launchctl 新 vs 旧

本项目用 `bootstrap` / `bootout` (macOS 10.10+)，**不用** `launchctl load` / `unload`（已 deprecated，错误语义模糊）。
