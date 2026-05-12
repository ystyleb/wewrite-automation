# Troubleshooting

## 1. `配置字段 X 缺失/为空/为 null`

`scripts/feishu_config.sh` 加载失败。检查：
- `~/.config/wewrite-automation/config.yaml` 是否存在
- 字段不能是 `~` / `null` / 空字符串 / 不存在
- `yq -r '.feishu.base_token' config.yaml` 手动验证

## 2. wewrite-execute 推送失败 + 飞书 Bot 收到「连续 N 次失败」

最常见原因：
- **IP 白名单错配**：公众号后台 → 设置 → 服务器配置 → 加入当前公网 IP
- **token 过期**：wewrite 主项目重新跑一次 auth
- **内容审核拒绝**：看 launchd-execute log 中具体错误码

处理后用 `/wewrite-republish` 跳过 LLM 直接重推送，不消耗 LLM 配额。

## 3. 时间到了 launchd 没触发

```bash
# 看 launchd 状态
launchctl print gui/$(id -u)/com.wewrite.execute | grep "next run"

# 如果 "state = waiting"：脚本可能已 exit code != 0，看上次错误
launchctl print gui/$(id -u)/com.wewrite.execute | grep "last exit"
```

Mac 睡眠时 launchd 不触发；醒后会补一次。

## 4. claude -p 撞配额限制

错误：`You've hit your limit · resets HH:MMpm`

- 11:00 execute-retry 之前已经被 morning + execute 用过；重置时间通常 12-13 点
- 当天用量用完无解，等次日

## 5. SKILL 无法触发（在 Claude Code 里 `/wewrite-base` 没反应）

- 检查 symlink：`ls -L ~/.claude/skills/wewrite-base/SKILL.md`
- 重启 Claude Code（symlink 改动通常需要 reload skill 列表）
- 检查 SKILL.md frontmatter 完整：`head -10 ~/.claude/skills/wewrite-base/SKILL.md`

## 6. 已知设计限制

详见 `known-issues.md`：
- 跨天调度死角（前一天的"写作中"记录不会被次日 execute 捡起）
- 同 media_id 风险（LLM 自作主张复用前一篇产物）
