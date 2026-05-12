#!/bin/bash
# wewrite-automation/integrations/lifeos/install.sh
#
# 原子安装：staging → plistlib lint → bootout 旧 → bootstrap 新；trap 覆盖到验证完成
#
# 用法：
#   ./install.sh           # 交互式确认
#   ./install.sh --yes     # 自动模式
#
# 配置环境变量（可选）：
#   INSTALL_PREFIX (默认 $HOME/.local)
#   WEWRITE_LOG_DIR (默认 $HOME/.local/log/wewrite-automation)

set -euo pipefail

# === 参数解析 ===
INTERACTIVE=true
for arg in "$@"; do
  case "$arg" in
    --yes|-y) INTERACTIVE=false ;;
    --help|-h)
      grep '^#' "$0" | head -15 | sed 's|^# \?||'
      exit 0
      ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_PREFIX="${INSTALL_PREFIX:-$HOME/.local}"
LOG_DIR="${WEWRITE_LOG_DIR:-$HOME/.local/log/wewrite-automation}"
LABELS=(com.wewrite.morning com.wewrite.execute com.wewrite.execute-retry com.wewrite.sync-stats)
GUI_UID=$(id -u)

# === 路径字符安全校验 ===
for path in "$INSTALL_PREFIX" "$LOG_DIR" "$HOME"; do
  case "$path" in
    *$'\n'*|*$'\r'*|*'&'*)
      echo "FATAL: 路径含非法字符 (& 或换行)：$path" >&2
      exit 1
      ;;
  esac
done

# === 确认 ===
if $INTERACTIVE; then
  echo "将安装："
  echo "  bin: $INSTALL_PREFIX/bin/wewrite-{morning,execute,execute-retry,sync-stats}"
  echo "  launchd: $HOME/Library/LaunchAgents/com.wewrite.*.plist (4 个)"
  echo "  log: $LOG_DIR"
  echo ""
  read -p "继续? (y/N) " yn
  [[ "$yn" == "y" || "$yn" == "Y" ]] || exit 1
fi

# === Phase A: Staging (v3 BLOCKER #4: 真用 plistlib) ===
STAGING=$(mktemp -d)
trap "rm -rf $STAGING" EXIT
echo "→ Staging: $STAGING"

mkdir -p "$STAGING/plists"

# 用 Python plistlib 读写 plist（验证 XML 结构合法 + 转写出二进制安全版）
python3 - "$SCRIPT_DIR/launchd" "$STAGING/plists" "$INSTALL_PREFIX" "$LOG_DIR" "$HOME" <<'PY'
import plistlib, os, sys

tmpl_dir, out_dir, install_prefix, log_dir, home = sys.argv[1:6]

substitutions = {
    "{{INSTALL_PREFIX}}": install_prefix,
    "{{LOG_DIR}}": log_dir,
    "{{HOME}}": home,
}

for fname in sorted(os.listdir(tmpl_dir)):
    if not fname.endswith(".plist.tmpl"):
        continue
    out_name = fname[:-5]  # 去掉 ".tmpl"
    src = os.path.join(tmpl_dir, fname)
    dst = os.path.join(out_dir, out_name)

    # Step 1: 占位符字符串替换（占位符在字符串字面量内，不破坏 XML）
    with open(src, "r") as f:
        content = f.read()
    for k, v in substitutions.items():
        content = content.replace(k, v)

    # Step 2: plistlib.loads 验证 XML 结构合法（catch 任何 typo）
    try:
        plist_dict = plistlib.loads(content.encode("utf-8"))
    except Exception as e:
        print(f"FATAL: {fname} plist 解析失败：{e}", file=sys.stderr)
        sys.exit(1)

    # Step 3: plistlib.dump 重写（标准化 XML，去除任何编辑器残留）
    with open(dst, "wb") as f:
        plistlib.dump(plist_dict, f)

    print(f"✓ {out_name}")
PY

# 额外 plutil lint 作为兜底（毕竟 plistlib 跟 launchd 解析器不完全相同）
for f in "$STAGING/plists"/*.plist; do
  plutil -lint "$f" >/dev/null || { echo "FATAL: $f plutil lint 失败" >&2; exit 1; }
done
echo "✓ 4 个 plist 通过 plistlib + plutil lint"

# === Phase B: 切换（v3 BLOCKER #3: trap ERR 覆盖到验证完成）===
BOOTED_OUT_OLD=()
BOOTSTRAPPED_NEW=()

rollback() {
  echo "" >&2
  echo "❌ install 失败，开始 rollback..." >&2
  # B.1: 卸载已 bootstrap 的新 label
  for label in "${BOOTSTRAPPED_NEW[@]}"; do
    launchctl bootout "gui/$GUI_UID/$label" 2>/dev/null || true
    rm -f "$HOME/Library/LaunchAgents/$label.plist"
  done
  # B.2: 重新 bootstrap 旧 label
  for old_label in "${BOOTED_OUT_OLD[@]}"; do
    if [[ -f "$HOME/Library/LaunchAgents/$old_label.plist" ]]; then
      launchctl bootstrap "gui/$GUI_UID" "$HOME/Library/LaunchAgents/$old_label.plist" 2>/dev/null || true
    fi
  done
  echo "❌ rollback 完成；运行 'launchctl list | grep wewrite' 验证" >&2
  exit 1
}
trap rollback ERR

# B.1: bootout 旧 com.lifeos.wewrite.* （如果存在）
for old_label in com.lifeos.wewrite.morning com.lifeos.wewrite.execute com.lifeos.wewrite.execute-retry com.lifeos.wewrite.sync-stats; do
  if launchctl print "gui/$GUI_UID/$old_label" >/dev/null 2>&1; then
    launchctl bootout "gui/$GUI_UID/$old_label"
    BOOTED_OUT_OLD+=("$old_label")
    echo "✓ bootout 旧: $old_label"
  fi
done

# B.2: 安装新 bin
mkdir -p "$INSTALL_PREFIX/bin" "$LOG_DIR"
for script in wewrite-morning wewrite-execute wewrite-execute-retry wewrite-sync-stats; do
  cp "$SCRIPT_DIR/bin/$script" "$INSTALL_PREFIX/bin/"
  chmod +x "$INSTALL_PREFIX/bin/$script"
done
echo "✓ 安装 4 个 bin 脚本"

# 安装 .env.example（不覆盖已有 .env）
[[ -f "$INSTALL_PREFIX/bin/.env" ]] || cp "$SCRIPT_DIR/bin/.env.example" "$INSTALL_PREFIX/bin/.env"

# B.3: 部署新 plist + bootstrap
for label in "${LABELS[@]}"; do
  cp "$STAGING/plists/$label.plist" "$HOME/Library/LaunchAgents/"
  launchctl bootstrap "gui/$GUI_UID" "$HOME/Library/LaunchAgents/$label.plist"
  BOOTSTRAPPED_NEW+=("$label")
  echo "✓ bootstrap 新: $label"
done

# === Phase C: 验证（trap ERR 仍生效 — 验证失败会触发 rollback）===
for label in "${LABELS[@]}"; do
  launchctl print "gui/$GUI_UID/$label" >/dev/null || {
    echo "FATAL: $label bootstrap 后 launchctl print 验证失败" >&2
    exit 1  # 触发 trap rollback
  }
done

# === 验证成功后才解除 trap ===
trap - ERR

echo ""
echo "✓ 安装完成。验证："
echo "  launchctl print gui/$GUI_UID/com.wewrite.execute"
echo "  $INSTALL_PREFIX/bin/wewrite-morning  # 手动跑一次"
echo ""
echo "如需回滚：./uninstall.sh"
