#!/usr/bin/env bash
# 生成一个新需求的目录骨架
# 用法: bash scripts/new_spec.sh <需求编号> <slug> <标题> [功能级别] [负责人]
# 例:   bash scripts/new_spec.sh 12345 weapon-affix "神兵词条框架" L
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TPL="$ROOT/templates"

ID="${1:-}"
SLUG="${2:-}"
TITLE="${3:-}"
LEVEL="${4:-L}"
OWNER="${5:-$(git config user.name 2>/dev/null || echo "待指派")}"
DATE="$(date +%Y-%m-%d)"

if [ -z "$ID" ] || [ -z "$SLUG" ] || [ -z "$TITLE" ]; then
  echo "用法: bash scripts/new_spec.sh <需求编号> <slug> <标题> [功能级别] [负责人]"
  echo "例:   bash scripts/new_spec.sh 12345 weapon-affix \"神兵词条框架\" L"
  exit 1
fi

if ! printf '%s' "$ID" | grep -qE '^[0-9]{5}$'; then
  echo "✗ 需求编号应为 5 位数字，当前：$ID"
  exit 1
fi

DIR="$ROOT/$ID-$SLUG"
if [ -e "$DIR" ]; then
  echo "✗ 目录已存在：$ID-$SLUG"
  exit 1
fi

mkdir -p "$DIR/config" "$DIR/checklists" "$DIR/images"

render() {  # $1=模板  $2=目标
  sed -e "s/{{ID}}/$ID/g" \
      -e "s/{{SLUG}}/$SLUG/g" \
      -e "s/{{TITLE}}/$TITLE/g" \
      -e "s/{{LEVEL}}/$LEVEL/g" \
      -e "s/{{OWNER}}/$OWNER/g" \
      -e "s/{{DATE}}/$DATE/g" \
      "$1" > "$2"
}

render "$TPL/spec.template.md"                       "$DIR/spec.md"
render "$TPL/images-README.template.md"              "$DIR/images/README.md"
render "$TPL/config.template.md"                     "$DIR/config/配表建议.md"
render "$TPL/checklist-requirements.template.md"     "$DIR/checklists/requirements.md"
render "$TPL/checklist-program.template.md"          "$DIR/checklists/program.md"
render "$TPL/checklist-qa.template.md"               "$DIR/checklists/qa.md"

echo "✓ 已生成 $ID-$SLUG"
echo
echo "接下来（按顺序）："
echo "  1. 填 $ID-$SLUG/spec.md —— 每节都有「✅ 本节通过条件」"
echo "  2. 设计稿放进 images/ 并在 images/README.md 登记版本台账，标出「当前有效」"
echo "  3. 跑 bash scripts/check_spec.sh $ID-$SLUG 看还差什么"
echo
echo "提示：功能域 ≥6 或 spec.md >1500 行时才需要造 modules/，"
echo "      届时复制 templates/modules-README.template.md 与 module.template.md。"
