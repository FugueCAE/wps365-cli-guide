#!/usr/bin/env bash
# wps365-cli 环境体检脚本
# 用途：一次性检查「装了吗 / 登了吗 / 过期没」，并给出下一步建议
# 用法：bash examples/check-auth.sh
set -u

ok()   { printf '  \033[32m✓\033[0m %s\n' "$1"; }
bad()  { printf '  \033[31m✗\033[0m %s\n' "$1"; }
info() { printf '  \033[36m·\033[0m %s\n' "$1"; }

echo ""
echo "wps365-cli 体检"
echo "----------------------------------------"

# 1. 是否安装
echo "[1/3] 检查安装"
if ! command -v wps365-cli >/dev/null 2>&1; then
  bad "未找到 wps365-cli"
  info "检查 ~/.local/bin 是否在 PATH：echo \$PATH | tr ':' '\\n' | grep -i local"
  info "详见 docs/01-install.md"
  echo ""
  exit 1
fi
ok "已安装：$(command -v wps365-cli)"
command -v wps365-cli >/dev/null && info "版本：$(wps365-cli --version 2>&1 | head -1)"

# 2. 配置目录
echo "[2/3] 检查配置目录"
CFG="${HOME}/.config/wps365-cli"
if [ -d "$CFG" ]; then
  ok "存在：$CFG"
  PERM=$(stat -c '%a' "$CFG" 2>/dev/null || stat -f '%Lp' "$CFG" 2>/dev/null || echo "?")
  info "目录权限：$PERM（建议对配置内文件执行 chmod 600）"
else
  bad "未找到 $CFG"
  info "可能尚未配置 Client ID，详见 docs/02-auth.md"
fi

# 3. 登录状态
echo "[3/3] 检查登录状态"
OUT=$(wps365-cli auth status 2>&1 || true)
echo "$OUT" | sed 's/^/    /'

echo ""
echo "----------------------------------------"
if echo "$OUT" | grep -qiE 'invalid_grant|refresh token not found'; then
  bad "认证已失效（refresh token 不存在）"
  info "下一步：wps365-cli auth login --device   ← 不要反复 refresh"
elif echo "$OUT" | grep -qiE 'expired|过期|not logged|未登录'; then
  bad "未登录或 Token 已过期"
  info "下一步：wps365-cli auth login --device"
elif echo "$OUT" | grep -qiE 'valid|有效|logged'; then
  ok "认证状态看起来正常"
  info "下一步：用只读命令读一份测试文档，确认数据层权限（docs/03-permissions.md）"
else
  info "输出无法自动判定，请人工阅读上方内容"
  info "若含 401 → 重新授权；若命令报错 → 见 docs/04-troubleshooting.md"
fi
echo ""
echo "详细说明：docs/03-permissions.md 与 docs/04-troubleshooting.md"
echo ""
