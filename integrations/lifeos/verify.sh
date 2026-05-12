#!/bin/bash
# wewrite-automation/integrations/lifeos/verify.sh
#
# 端到端冒烟（v3 BLOCKER #B2: source feishu_config.sh 头部就做）
# 6 项检查：lark-cli auth / SKILL symlink / morning / sync-stats / TCC FDA / launchctl 状态

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_PREFIX="${INSTALL_PREFIX:-$HOME/.local}"
CLAUDE_SKILLS="${CLAUDE_SKILLS:-$HOME/.claude/skills}"
WEWRITE_LOG_DIR="${WEWRITE_LOG_DIR:-$HOME/.local/log/wewrite-automation}"

# v3 BLOCKER #B2 修复：source feishu_config.sh
if ! source "$CLAUDE_SKILLS/wewrite-base/scripts/feishu_config.sh"; then
  echo "FATAL: 飞书配置加载失败（见上方错误）" >&2
  exit 1
fi

PASS=0
FAIL=0

check() {
  local name="$1"; shift
  if "$@"; then
    echo "✓ $name"
    PASS=$((PASS + 1))
  else
    echo "✗ $name"
    FAIL=$((FAIL + 1))
  fi
}

echo "=== 1/6 lark-cli auth ==="
check "lark-cli 能查询写作计划表" \
  bash -c "lark-cli base +record-list --base-token '$WEWRITE_BASE_TOKEN' --table-id '$WEWRITE_TBL_PLAN' --limit 1 >/dev/null 2>&1"

echo ""
echo "=== 2/6 wewrite-base SKILL 可见性 ==="
check "SKILL.md 通过 symlink 可读" test -r "$CLAUDE_SKILLS/wewrite-base/SKILL.md"
check "feishu_config.sh 可执行" test -x "$CLAUDE_SKILLS/wewrite-base/scripts/feishu_config.sh"

echo ""
echo "=== 3/6 wewrite-republish SKILL ==="
check "SKILL.md 通过 symlink 可读" test -r "$CLAUDE_SKILLS/wewrite-republish/SKILL.md"

echo ""
echo "=== 4/6 launchctl 4 个 wewrite 任务都在 ==="
GUI_UID=$(id -u)
for label in com.wewrite.morning com.wewrite.execute com.wewrite.execute-retry com.wewrite.sync-stats; do
  check "$label 加载中" launchctl print "gui/$GUI_UID/$label"
done

echo ""
echo "=== 5/6 wewrite-morning 手跑 dry run（不真发，看脚本能不能启动到 claude）==="
if [[ -x "$INSTALL_PREFIX/bin/wewrite-morning" ]]; then
  echo "  脚本可执行 ✓"
  echo "  手动 run：$INSTALL_PREFIX/bin/wewrite-morning"
  echo "  （此处不真跑——会消耗 LLM 配额。需要真测时单独 bash $INSTALL_PREFIX/bin/wewrite-morning）"
else
  echo "✗ wewrite-morning 不可执行"
  FAIL=$((FAIL + 1))
fi

echo ""
echo "=== 6/6 TCC/FDA 探针（检查日志有无权限错误）==="
if [[ -d "$WEWRITE_LOG_DIR" ]]; then
  if grep -lE "Operation not permitted|denied" "$WEWRITE_LOG_DIR"/*.log 2>/dev/null; then
    echo "✗ 上面文件含权限错误——可能 launchd 路径变了，需要重新授权 Full Disk Access"
    echo "   系统设置 → 隐私与安全性 → 完全磁盘访问权限 → 添加 bash"
    FAIL=$((FAIL + 1))
  else
    echo "✓ 无权限错误"
    PASS=$((PASS + 1))
  fi
else
  echo "  日志目录还不存在，跳过（首次安装正常）"
fi

echo ""
echo "==================================================="
echo "  结果：PASS=$PASS  FAIL=$FAIL"
echo "==================================================="

[[ $FAIL -eq 0 ]] || exit 1
