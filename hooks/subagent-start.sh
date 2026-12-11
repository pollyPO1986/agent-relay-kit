#!/bin/bash
# subagent-start.sh — 子代理硬規則注入 hook（全域，掛 ~/.claude/settings.json 的 SubagentStart）。
#
# 用途：每個子代理開始時，用 hookSpecificOutput.additionalContext 把硬規則注入它的 context。
#   SessionStart／UserPromptSubmit 的注入只進主對話、不進子代理，這支補上子代理那一層（hooks/README.md §9）。
#   實測（Claude Code 2.1.337）：general-purpose、Explore、Plan、自訂 agent、fork 都會觸發，注入內容有進子代理。
# 注入內容：
#   ①回覆語言一行：讀 ~/.claude/personal/_global.md 的 setup:language（做法同 task-card-session.sh）；
#     讀不到、值是 TODO、死連結時，改注入「照主對話使用的語言回報」（不是不印）。
#   ②同目錄 subagent-rules.md 裡以「- 」開頭的行（規則清單只住那裡）。規則檔不見時注入一行警告。
# 為什麼不依賴 jq：輸出必須是 JSON，但這支不能「缺工具就靜默退出」——那樣壞了也沒人知道。
#   JSON 跳脫用純 bash 做（內容是本 repo 自己的文字）；stdin 的事件內容用不到，讀掉即可。
# 執行期錯誤：印一行到 stderr 後 exit 0（SubagentStart 不能阻止子代理建立，exit 碼只影響錯誤顯示）。
#   語法錯誤會在執行前就 exit 2，trap 攔不到（rules/KNOWN_ISSUES.md §4）：改這支要跑 tests/run-hook-tests.sh。
# bash 3.2 相容。

set -uo pipefail
trap 'echo "subagent-start.sh：執行期錯誤，這次子代理沒有注入硬規則" >&2; exit 0' ERR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RULES="${SCRIPT_DIR}/subagent-rules.md"

cat > /dev/null   # stdin 是事件 JSON，這支用不到

# lang_line：依 setup:language 產生語言規則一行
lang_line() {
  local g="${HOME}/.claude/personal/_global.md" code=""
  if [ -r "${g}" ]; then
    code="$(grep -m1 '^setup:language=' "${g}" 2>/dev/null | cut -d= -f2- | tr -d '[:space:]')"
  fi
  case "${code}" in
    ""|TODO) printf '%s' '- 回覆語言：照指揮官（主對話）使用的語言回報（個人層 setup:language 讀不到）。' ;;
    zh-TW) printf '%s' '- 全程使用正體中文（台灣）回覆，包括給指揮官的回報、表格與條列；若你正用英文，立即切回。' ;;
    *) printf -- '- Always reply in %s, including your report to the main agent (setup:language).' "${code}" ;;
  esac
}

# json_escape：把字串轉成 JSON 字串內容（反斜線、雙引號、tab、換行）
json_escape() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//$'\t'/\\t}"
  s="${s//$'\n'/\\n}"
  s="${s//$'\r'/}"
  printf '%s' "${s}"
}

ctx="子代理硬規則（SubagentStart hook 注入，全文 ${RULES}）："
ctx="${ctx}"$'\n'"$(lang_line)"
if [ -r "${RULES}" ]; then
  rules="$(grep '^- ' "${RULES}" 2>/dev/null || true)"
  if [ -n "${rules}" ]; then
    ctx="${ctx}"$'\n'"${rules}"
  else
    ctx="${ctx}"$'\n'"- （警告：${RULES} 裡沒有規則行，只注入了語言規則）"
  fi
else
  ctx="${ctx}"$'\n'"- （警告：規則檔 ${RULES} 不見了，只注入了語言規則）"
fi

printf '{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"%s"}}\n' "$(json_escape "${ctx}")"
exit 0
