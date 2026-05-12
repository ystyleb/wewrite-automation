# Setup: 飞书多维表格

如何为 wewrite-automation 准备飞书多维表格 + 获取 token + 写 config.yaml。

## 1. 建多维表格 (Base)

1. 登录飞书 → 新建多维表格
2. 复制 URL，形如：`https://your-tenant.feishu.cn/base/PExxxxxxxxxxxxx?table=tblxxxxxxxxx`
3. 提取：
   - **tenant**：`your-tenant`（URL 中间的子域名）
   - **base_token**：`PE...` 部分（URL 的 `/base/` 后到 `?` 之前）

## 2. 在 Base 内建 4 张表

按 `skills/wewrite-base/SKILL.md` 的「Base Schema 依赖」段建立 4 张表 + 对应字段：

| 表名 | 字段（关键的）|
|---|---|
| 选题候选区 | 候选选题、状态（单选）、对应账号（单选）、热点来源、匹配度评分、切入角度、推荐框架、热点URL |
| 今日写作计划 | 计划日期（日期）、选题标题、对应账号、写作状态、框架类型、选题记录ID、重试次数、markdown 路径、封面图路径、文章标题、media_id、发布结果、备注 |
| 文章总览 | 标题、对应账号、推送日期、框架类型、media_id、字数、阅读量、分享量、点赞量、阅读率 |
| 账号配置 | （可暂为空，后续扩展用）|

每张表建好后从 URL 提取对应的 `tblxxxxxxxxx` 表 id。

## 3. 获取 user_open_id（飞书 Bot 通知接收人）

```bash
# 装 lark-cli（如未装）
brew install lark-cli  # 或参考 lark-cli 官方仓库

# 登录
lark-cli auth login

# 搜索自己
lark-cli contact +user-search --keyword "你的姓名"
# 取返回结果中的 open_id（ou_ 开头）
```

## 4. 写 config.yaml

```bash
mkdir -p ~/.config/wewrite-automation
cp skills/wewrite-base/config.example.yaml ~/.config/wewrite-automation/config.yaml
$EDITOR ~/.config/wewrite-automation/config.yaml
```

填入：
- `feishu.base_token` = 第 1 步的 base_token
- `feishu.base_url` = 完整 URL，含 base_token（用于 Bot 通知里给跳转链接）
- `feishu.tables.*` = 第 2 步的 4 个 table id
- `notify.user_open_id` = 第 3 步的 open_id
- `clients.*` = 你的账号映射（飞书"对应账号"字段值 → wewrite client slug，参考 `~/.claude/skills/wewrite/clients/` 下的目录名）

## 5. 验证

```bash
source skills/wewrite-base/scripts/feishu_config.sh
echo $WEWRITE_BASE_TOKEN  # 应该看到你的 token
lark-cli base +record-list --base-token "$WEWRITE_BASE_TOKEN" --table-id "$WEWRITE_TBL_PLAN" --limit 1
```

返回 JSON 即配置正确。

## 故障排查

| 错误 | 原因 | 解法 |
|---|---|---|
| `ERROR: 需要 yq` | 没装 yq | `brew install yq` |
| `配置字段 X 缺失/为空/为 null` | config.yaml 漏字段或值是 `~` / `null` / 空字符串 | 检查字段填写 |
| `lark-cli: command not found` | lark-cli 没装 | 装 lark-cli |
| `Permission denied` (lark-cli) | 没登录或 token 过期 | `lark-cli auth login` |
