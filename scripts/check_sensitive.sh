#!/usr/bin/env bash
# 提交前敏感信息自查：bash scripts/check_sensitive.sh
# 命中可疑内容会红色列出，退出码 1；全部通过退出码 0

set -u

RED=$'\033[31m'; GRN=$'\033[32m'; YEL=$'\033[33m'; RST=$'\033[0m'

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1

fail=0

scan() {
  local label="$1" pattern="$2" allow="${3:-}"
  local hits
  hits=$(grep -rInE "$pattern" . \
    --exclude-dir=.git \
    --exclude-dir=node_modules \
    --exclude-dir=dist \
    --exclude-dir=docs \
    --exclude-dir=templates \
    --exclude=.gitignore \
    --exclude=check_sensitive.sh \
    --exclude=check_spec.sh \
    2>/dev/null)

  if [ -n "${allow:-}" ] && [ -n "$hits" ]; then
    hits=$(printf '%s\n' "$hits" | grep -vE "$allow")
  fi

  if [ -n "$hits" ]; then
    printf '%s\n' "${RED}✗ ${label}${RST}"
    printf '%s\n' "$hits" | head -15 | sed 's/^/    /'
    printf '\n'
    fail=1
  else
    printf '%s\n' "${GRN}✓ ${label}${RST}"
  fi
}

echo ""
echo "== 脱敏自查 =="
echo ""

scan "内部/企业系统链接"   'https?://[^ )]*(confluence|wiki|feishu|larksuite|tapd|jira|gitlab|jenkins|internal|\.corp|\.local)'
scan "内网 IP 与本地绝对路径" '(192\.168\.[0-9]+\.[0-9]+|10\.[0-9]+\.[0-9]+\.[0-9]+|172\.(1[6-9]|2[0-9]|3[01])\.[0-9]+\.[0-9]+|[A-Za-z]:[\\/]Users[\\/]|/Users/[A-Za-z0-9_.-]+/)'
scan "手机号"             '1[3-9][0-9]{9}'
scan "非本人邮箱"          '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.(com|cn|net|org|io)' '2653673961@qq\.com'
scan "保密标记"            '(机密|内部资料|禁止外传|仅限内部|不得外传|Confidential|Internal Only)'
scan "疑似密钥"            '(api[_-]?key|secret|passwd|password|token)[[:space:]]*[:=][[:space:]]*[A-Za-z0-9_\-]{6,}'
scan "未替换的占位符"        '(【[^】]*】|\bTODO\b|\bFIXME\b|\bXXX\b|待补充|your-?name)'

echo ""
echo "== 文件类型检查 =="
echo ""
bad=$(find . -type f \
  \( -name '*.docx' -o -name '*.doc' -o -name '*.xlsx' -o -name '*.xls' \
     -o -name '*.pptx' -o -name '*.ppt' -o -name '*.pdf' -o -name '*.pem' -o -name '*.key' \) \
  -not -path './.git/*' 2>/dev/null)

if [ -n "$bad" ]; then
  printf '%s\n' "${YEL}! 目录中存在原始文档（.gitignore 已拦截，除非用 git add -f）：${RST}"
  printf '%s\n' "$bad" | sed 's/^/    /'
else
  printf '%s\n' "${GRN}✓ 未发现 docx/xlsx/pptx/pdf 等原始文档${RST}"
fi

echo ""
if [ "$fail" -eq 0 ]; then
  printf '%s\n' "${GRN}全部通过，可以提交。${RST}"
  echo ""
  exit 0
else
  printf '%s\n' "${RED}存在可疑内容，请处理后再提交。${RST}"
  echo ""
  exit 1
fi
