#!/bin/bash
# 加载飞书 Base 配置 → 注入环境变量
# 用法：source scripts/feishu_config.sh
#
# 设计原则：fail-loud
# 任何配置问题（yq 缺失、文件缺失、字段空、字段为 "null" 字面量）立即 exit 1
# 不留默认值漏洞。

CONFIG_FILE="${WEWRITE_BASE_CONFIG:-$HOME/.config/wewrite-automation/config.yaml}"

# === yq 版本检测（mikefarah/yq v4+）===
if ! command -v yq >/dev/null 2>&1; then
  echo "ERROR: 需要 yq（YAML 解析器）。安装：brew install yq" >&2
  return 1 2>/dev/null || exit 1
fi

YQ_VERSION_RAW=$(yq --version 2>&1 | head -1)
# mikefarah/yq v4+ 输出格式："yq (https://github.com/mikefarah/yq/) version v4.x.x"
if ! echo "$YQ_VERSION_RAW" | grep -qE "mikefarah.*version v?[4-9]"; then
  echo "ERROR: 需要 mikefarah/yq v4+，当前：$YQ_VERSION_RAW" >&2
  echo "       brew uninstall yq && brew install yq" >&2
  return 1 2>/dev/null || exit 1
fi

# === 配置文件检查 ===
if [[ ! -r "$CONFIG_FILE" ]]; then
  echo "ERROR: 配置文件未找到或不可读：$CONFIG_FILE" >&2
  echo "       mkdir -p \"\$(dirname \"$CONFIG_FILE\")\"" >&2
  echo "       cp $(dirname "${BASH_SOURCE[0]:-$0}")/../config.example.yaml $CONFIG_FILE" >&2
  echo "       然后填入实际值" >&2
  return 1 2>/dev/null || exit 1
fi

# === 加载字段（含 null 过滤）===
# YAML null 有多种形态：字段不存在 / 显式 null / 显式 ~ / 空字符串
# 用 yq 的 // "" 运算符把所有 null/missing 形态归一化成空字符串
_load_field() {
  local var_name=$1
  local yaml_path=$2
  local value
  value=$(yq -r "$yaml_path // \"\"" "$CONFIG_FILE")
  if [[ -z "$value" ]]; then
    echo "ERROR: 配置字段 $yaml_path 缺失/为空/为 null（在 $CONFIG_FILE）" >&2
    return 1
  fi
  printf -v "$var_name" '%s' "$value"
  export "$var_name"
}

_load_field WEWRITE_BASE_TOKEN     '.feishu.base_token' || return 1 2>/dev/null || exit 1
_load_field WEWRITE_BASE_URL       '.feishu.base_url' || return 1 2>/dev/null || exit 1
_load_field WEWRITE_TBL_TOPICS     '.feishu.tables.topic_candidates' || return 1 2>/dev/null || exit 1
_load_field WEWRITE_TBL_PLAN       '.feishu.tables.daily_plan' || return 1 2>/dev/null || exit 1
_load_field WEWRITE_TBL_OVERVIEW   '.feishu.tables.article_overview' || return 1 2>/dev/null || exit 1
_load_field WEWRITE_TBL_ACCOUNTS   '.feishu.tables.account_config' || return 1 2>/dev/null || exit 1
_load_field WEWRITE_USER_OPEN_ID   '.notify.user_open_id' || return 1 2>/dev/null || exit 1

unset -f _load_field
