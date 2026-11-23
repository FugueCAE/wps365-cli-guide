#!/usr/bin/env bash
# wps365-cli 环境体检脚本
# 作用：一次检查「装了吗 / 配了吗 / 登了吗 / 权限范围够不够」，并给出下一步命令
# 用法：bash examples/check-auth.sh
# 说明：输出中会包含 client_id 等敏感信息，请勿截图外发。
set -u

ok()   { printf '  \033[32m✓\033[0m %s\n' "$1"; }
bad()  { printf '  \033[31m✗\033[0m %s\n' "$1"; }
info() { printf '  \033[36m·\033[0m %s\n' "$1"; }
sep()  { printf -- '----------------------------------------\n'; }

echo ""
echo "wps365-cli 体检"
sep

# ---------- 1. 安装 ----------
echo "[1/4] 安装"
if ! command -v wps365-cli >/dev/null 2>&1; then
  bad "未找到 wps365-cli"
  info "检查 PATH：echo \$PATH | tr ':' '\\n' | grep -i local"
  info "详见 docs/01-install.md"
  echo ""; exit 1
fi
ok "已安装：$(command -v wps365-cli)"
info "版本：$(wps365-cli --version 2>&1 | head -1)"

# ---------- 2. 凭据配置 ----------
echo "[2/4] 凭据配置"
STATUS_JSON=$(wps365-cli auth status 2>/dev/null || true)

if [ -z "$STATUS_JSON" ]; then
  bad "auth status 无输出，可能命令异常"
  info "详见 docs/04-troubleshooting.md"
  echo ""; exit 1
fi

CID=$(printf '%s' "$STATUS_JSON" | python3 -c "import sys,json;d=json.load(sys.stdin);print(d.get('client_id_configured'))" 2>/dev/null || echo "unknown")
if [ "$CID" = "True" ] || [ "$CID" = "true" ]; then
  ok "client_id 已配置"
else
  bad "client_id 未配置"
  info "下一步：wps365-cli auth setup（需要管理员提供 client_id / client_secret）"
fi

# ---------- 3. 登录状态 ----------
echo "[3/4] 登录状态"
ST=$(printf '%s' "$STATUS_JSON" | python3 -c "import sys,json;d=json.load(sys.stdin);print(d.get('delegated',{}).get('status',''))" 2>/dev/null || echo "")
SEC=$(printf '%s' "$STATUS_JSON" | python3 -c "import sys,json;d=json.load(sys.stdin);print(d.get('delegated',{}).get('remaining_seconds',0))" 2>/dev/null || echo 0)
EXPT=$(printf '%s' "$STATUS_JSON" | python3 -c "import sys,json;d=json.load(sys.stdin);print(d.get('delegated',{}).get('access_token_expires_at',''))" 2>/dev/null || echo "")

info "delegated.status = ${ST:-未知}"
info "剩余秒数 = ${SEC}"
[ -n "$EXPT" ] && info "原定过期时间 = ${EXPT}"

if [ "$ST" = "expired" ] || [ "${SEC:-0}" = "0" ]; then
  bad "凭证已过期"
  info "下一步：wps365-cli auth login --device   ← 不要反复 refresh"
elif [ -n "$ST" ]; then
  ok "凭证状态正常"
else
  bad "未登录"
  info "下一步：wps365-cli auth login --device"
fi

# ---------- 4. 权限范围 ----------
echo "[4/4] 权限范围"
SCOPES=$(printf '%s' "$STATUS_JSON" | python3 -c "
import sys,json
d=json.load(sys.stdin)
for s in d.get('delegated',{}).get('granted_scopes',[]) or []:
    print(s)
" 2>/dev/null || true)

if [ -z "$SCOPES" ]; then
  info "未读取到 granted_scopes"
else
  printf '%s\n' "$SCOPES" | sed 's/^/    - /'
fi

echo ""
sep
echo "后续建议："
echo "  1) 确认身份：wps365-cli user me"
echo "  2) 测试只读：wps365-cli drive list"
echo "  3) 团队文档：wps365-cli drive doclib"
echo ""
echo "详细说明：docs/03-permissions.md 、docs/04-troubleshooting.md"
echo ""
