#!/bin/bash
# wewrite-automation/integrations/lifeos/uninstall.sh
#
# 卸载所有 com.wewrite.* launchd 任务 + 删除 bin 脚本
# 注意：不删除 .env / 日志 / 备份目录（用户自己清理）

set -euo pipefail

INSTALL_PREFIX="${INSTALL_PREFIX:-$HOME/.local}"
LABELS=(com.wewrite.morning com.wewrite.execute com.wewrite.execute-retry com.wewrite.sync-stats)
GUI_UID=$(id -u)

INTERACTIVE=true
for arg in "$@"; do
  case "$arg" in
    --yes|-y) INTERACTIVE=false ;;
  esac
done

if $INTERACTIVE; then
  echo "将卸载："
  for label in "${LABELS[@]}"; do
    echo "  - $label (launchd + plist)"
  done
  echo "  - $INSTALL_PREFIX/bin/wewrite-{morning,execute,execute-retry,sync-stats}"
  echo ""
  echo "不会删除："
  echo "  - $INSTALL_PREFIX/bin/.env"
  echo "  - 日志目录 / 备份目录"
  echo ""
  read -p "继续? (y/N) " yn
  [[ "$yn" == "y" || "$yn" == "Y" ]] || exit 1
fi

# bootout
for label in "${LABELS[@]}"; do
  if launchctl print "gui/$GUI_UID/$label" >/dev/null 2>&1; then
    launchctl bootout "gui/$GUI_UID/$label"
    echo "✓ bootout: $label"
  fi
  rm -f "$HOME/Library/LaunchAgents/$label.plist"
done

# 删 bin
for script in wewrite-morning wewrite-execute wewrite-execute-retry wewrite-sync-stats; do
  rm -f "$INSTALL_PREFIX/bin/$script"
done

echo ""
echo "✓ uninstall 完成"
echo "  保留：$INSTALL_PREFIX/bin/.env（含本机配置）"
