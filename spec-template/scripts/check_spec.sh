#!/usr/bin/env bash
# 规格文档机械自查：只判"能被机器判定"的那部分
# 用法: bash scripts/check_spec.sh [--strict] [需求目录 ...]
#   不带参数  : 扫描根目录与 example/ 下所有 5 位编号目录
#   --strict  : 把警告也视为失败
#
# 退出码: 0 = 全过（strict 下警告亦为 0）, 1 = 有失败项
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STRICT=0
TARGETS=()
for a in "$@"; do
  if [ "$a" = "--strict" ]; then STRICT=1; else TARGETS+=("$a"); fi
done

if [ ${#TARGETS[@]} -eq 0 ]; then
  while IFS= read -r d; do TARGETS+=("$d"); done < <(
    find "$ROOT" -mindepth 1 -maxdepth 2 -type d -name '[0-9][0-9][0-9][0-9][0-9]-*' \
      -not -path '*/templates/*' -not -path '*/node_modules/*' | sort
  )
fi

if [ ${#TARGETS[@]} -eq 0 ]; then
  echo "未找到需求目录（应为 5 位编号开头，如 13250-xxx）"
  exit 0
fi

FAILS=0
WARNS=0
f() { printf '  \033[31m✗\033[0m %s\n' "$*"; FAILS=$((FAILS+1)); }
w() { printf '  \033[33m!\033[0m %s\n' "$*"; WARNS=$((WARNS+1)); }
ok() { printf '  \033[32m✓\033[0m %s\n' "$*"; }

BAN='大概是|应该是|可能是|参考一下|之后再说|暂定如此|差不多|大概能'

for d in "${TARGETS[@]}"; do
  [ -d "$d" ] || { echo "跳过（不存在）: $d"; continue; }
  name="$(basename "$d")"
  echo
  echo "▶ $name"

  # --- 1. 工件完整性 ---
  for f_ in "spec.md" "images/README.md" "checklists/requirements.md" \
            "checklists/program.md" "checklists/qa.md"; do
    [ -f "$d/$f_" ] || f "缺工件: $f_"
  done
  if ! ls "$d"/config/*.md >/dev/null 2>&1; then
    f "缺工件: config/配表建议.md"
  fi
  [ -f "$d/spec.md" ] || continue

  SPEC="$d/spec.md"

  # --- 2. 未替换占位符 ---
  ph=$(grep -oE '\{\{[^}]*\}\}|TODO|FIXME|XXX|【待' "$SPEC" 2>/dev/null | sort -u | head -6)
  if [ -n "$ph" ]; then
    n=$(grep -oE '\{\{[^}]*\}\}|TODO|FIXME|XXX|【待' "$SPEC" 2>/dev/null | wc -l | tr -d ' ')
    f "spec.md 有 $n 处未填内容，例：$(printf '%s' "$ph" | tr '\n' ' ')"
  else
    ok "spec.md 无未替换占位符"
  fi

  # --- 3. 禁词（constitution 第三条） ---
  hit=$(grep -nE "$BAN" "$SPEC" 2>/dev/null | head -3)
  if [ -n "$hit" ]; then
    f "spec.md 出现禁用表述（应改标 [NEEDS CLARIFICATION]）："
    printf '%s\n' "$hit" | sed 's/^/      /'
  fi

  # --- 4. 文档状态取值 ---
  st=$(grep -m1 -E '文档状态' "$SPEC" 2>/dev/null)
  if [ -z "$st" ]; then
    f "缺「文档状态」字段"
  elif ! printf '%s' "$st" | grep -qE '草稿|待澄清|已冻结|已废弃'; then
    f "文档状态取值不合法（仅允许 草稿/待澄清/已冻结/已废弃）"
  fi

  # --- 5. 设计依据 ≥3 条 ---
  dep=$(awk '/^## .*设计依据/{f=1;next} /^## /{if(f)exit} f' "$SPEC")
  ndep=$(printf '%s\n' "$dep" | grep -c '^- ' || true)
  if [ "$ndep" -lt 3 ]; then
    f "设计依据仅 $ndep 条（要求 ≥3，且每条能定位到文档章节/图版本）"
  else
    ok "设计依据 $ndep 条"
  fi

  # --- 6. 澄清日志 Q/A 配对 ---
  nq=$(grep -c 'Q：' "$SPEC" || true)
  na=$(grep -c 'A：' "$SPEC" || true)
  if [ "$nq" -gt 0 ] && [ "$nq" -ne "$na" ]; then
    f "Clarifications 有 $nq 个 Q 但 $na 个 A（每条 Q 必须有结论，未定就标 NEEDS CLARIFICATION）"
  fi

  # --- 7. 待澄清章节与阻塞项 ---
  if ! grep -qE '^## .*待澄清' "$SPEC"; then
    f "缺「待澄清」章节"
  else
    # 只统计「待澄清」章节内的未决项，避免把模板说明里的示例字样算进来
    sec=$(awk '/^## .*待澄清/{f=1;next} /^## /{if(f)exit} f' "$SPEC")
    open=$(printf '%s\n' "$sec" | grep -c 'NEEDS CLARIFICATION' || true)
    [ "$open" -gt 0 ] && w "待澄清章节仍有 $open 处未决项，确认每条有负责人与关闭阶段"
  fi

  # --- 8. 验收场景编号 ---
  if ! grep -qE '\| *(S|T|M)-[0-9]' "$SPEC"; then
    w "未见编号验收场景（形如 | S-01 |），无法与规则逐条映射"
  fi
  grep -qE '边界与异常|异常场景' "$SPEC" || f "缺「边界与异常场景」小节（逐条列，不得省略）"
  grep -qE '负向验收|不该发生' "$SPEC" || w "未见负向验收，非目标可能未被验证"

  # --- 9. 拆分阈值（constitution 第五条） ---
  lines=$(wc -l < "$SPEC" | tr -d ' ')
  if [ "$lines" -gt 1500 ]; then
    mods=$(find "$d/modules" -name '*.md' ! -name 'README.md' 2>/dev/null | wc -l | tr -d ' ')
    if [ "$mods" -eq 0 ]; then
      f "spec.md 已 $lines 行（>1500）但 modules/ 未拆分"
    else
      ok "spec.md $lines 行，已拆 $mods 个模块"
    fi
  fi

  # --- 10. 配置与图片台账 ---
  cfg=$(ls "$d"/config/*.md 2>/dev/null | head -1 || true)
  if [ -n "$cfg" ]; then
    grep -qE '占位 ?id' "$cfg" || w "config 缺「占位 id 声明」（正式 id 不得写入建议文档）"
    grep -qE '导表校验' "$cfg" || f "config 缺「导表校验」清单"
    grep -qE '待补' "$cfg" && w "config 仍有「待补」项，确认已进 spec 待澄清表"
  fi
  if [ -f "$d/images/README.md" ]; then
    grep -q '当前有效' "$d/images/README.md" || w "images/README.md 未标明「当前有效」版本"
  fi

  # --- 11. 变更记录 ---
  grep -qE '^## .*变更记录' "$SPEC" || f "缺「变更记录」章节（冻结后每次改动都要留痕）"
done

echo
echo "──────────────────────────────"
echo "失败 $FAILS 项，警告 $WARNS 项"
if [ "$FAILS" -gt 0 ]; then
  echo "→ 未通过。失败项必须修复；警告项进待澄清或补写。"
  exit 1
fi
if [ "$STRICT" -eq 1 ] && [ "$WARNS" -gt 0 ]; then
  echo "→ --strict 模式下警告视为失败。"
  exit 1
fi
echo "→ 通过（脚本只判机械项，规则是否讲清楚仍需人工评审）。"
exit 0
