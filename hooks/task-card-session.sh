#!/bin/bash
# task-card-session.sh — Claude Code 需求卡注入 hook（全域，掛 ~/.claude/settings.json 兩個事件）。
#
# 用途：依 stdin JSON 的 hook_event_name 分流，把同目錄 task-card.md（需求卡規則）注入模型 context
#   （兩事件的 plain-text stdout 都會注入）：
#   - SessionStart（matcher startup|resume|clear）：印全文一次。
#     不含 compact：壓縮後已有 handoff-remind.sh 注入「先讀 HANDOFF」，不疊加（hooks/README.md §6）；
#     matcher 已排除 compact，這裡再檢查 source 一次當保險（matcher 設定漂移時仍不疊加）。
#   - UserPromptSubmit：至多兩行。
#     ①需求卡提醒＋全文路徑（省 token）。不印：放行／暫緩回覆（開始派工、不要派工、先放著，含其後接補充）
#       與 slash command（「/名稱」後接空白或結尾；/Users/… 這類路徑開頭的訊息照常印）。hook 分不出「新任務」與「追問」，這層語意判斷寫在 task-card.md 開頭交給模型。
#     ②語言提醒：除了空訊息，每則都印（含開始派工、slash command——之後常接長段作業與結構化回報，最容易滑成別的語言）。
#       語言讀 ~/.claude/personal/_global.md 的 setup:language（/setup 寫入）；讀不到、值是 TODO、死連結＝不印。
#   缺工具警告：開場（SessionStart startup|resume|clear）時，jq 或 perl 不在 PATH 就先印一行 ⚠️。
#     其他 hook 缺工具都是靜默 exit 0（守門、需求卡、機密掃描會全部失效而沒人知道），警告集中在這裡印一次（hooks/README.md §6）。
# 限制：只保證「注入」，不保證模型照做；要硬擋改檔需另加 PreToolUse 閘門（hooks/README.md §6）。
# 模板路徑以本腳本所在目錄定位（不用 CLAUDE_PROJECT_DIR——全域 hook 在別的專案跑時那是別的 repo）。
# 執行期錯誤＝靜默 exit 0（不能因 hook 壞掉卡住開 session 或送訊息）。
#   語法錯誤除外：bash 在執行前就以 exit 2 結束，trap 攔不到，UserPromptSubmit 會擋下訊息（rules/KNOWN_ISSUES.md §4）。
# bash 3.2 相容；依賴 jq。

set -euo pipefail
trap 'exit 0' ERR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CARD="${SCRIPT_DIR}/task-card.md"

input="$(cat)"
[ -n "${input}" ] || exit 0

# 缺 jq／perl 時其他 hook 會「缺工具就 exit 0」靜默失效；在這裡集中檢查，只在開場（SessionStart startup|resume|clear）印一行警告。
# 判斷事件不能靠 jq（可能正好缺），用 bash 正則比對原始 JSON。不缺工具時這段零輸出。
missing_warning() {
  local msg="" re_ss='"hook_event_name"[[:space:]]*:[[:space:]]*"SessionStart"' re_src='"source"[[:space:]]*:[[:space:]]*"(startup|resume|clear)"'
  [[ "${input}" =~ ${re_ss} ]] || return 0
  [[ "${input}" =~ ${re_src} ]] || return 0
  command -v jq >/dev/null 2>&1 || msg="找不到 jq：指令守門、需求卡、開場機密掃描、HANDOFF 快照與壓縮後提醒都不會運作"
  command -v perl >/dev/null 2>&1 || msg="${msg:+${msg}；}找不到 perl：HANDOFF 自動快照不會寫入"
  [ -z "${msg}" ] || printf '⚠️ hooks 部分失效——%s。請告訴使用者這台機器缺這些工具（不要自行安裝，照 rules/LOCAL_TOOLBOX.md §1 提案）；裝好後開新 session 才會恢復。\n' "${msg}"
}
missing_warning

command -v jq >/dev/null 2>&1 || exit 0
[ -f "${CARD}" ] || exit 0

event="$(printf '%s' "${input}" | jq -r '.hook_event_name // ""' 2>/dev/null)" || exit 0

# lang_reminder：印一行語言提醒；設定讀不到就什麼都不印
lang_reminder() {
  local g="${HOME}/.claude/personal/_global.md" code
  [ -r "${g}" ] || return 0
  code="$(grep -m1 '^setup:language=' "${g}" 2>/dev/null | cut -d= -f2- | tr -d '[:space:]')" || return 0
  case "${code}" in
    ""|TODO) ;;
    zh-TW) printf '🌐 全程使用正體中文（台灣）回覆，表格、條列、工具作業後的回報也一樣；若你正用英文，立即切回。\n' ;;
    *) printf '🌐 Always reply in %s (setup:language).\n' "${code}" ;;
  esac
}

case "${event}" in
  SessionStart)
    source_type="$(printf '%s' "${input}" | jq -r '.source // ""' 2>/dev/null)" || exit 0
    case "${source_type}" in
      startup|resume|clear) cat "${CARD}" ;;
    esac
    ;;
  UserPromptSubmit)
    prompt="$(printf '%s' "${input}" | jq -r '.prompt // ""' 2>/dev/null)" || exit 0
    # 去掉開頭空白，避免「  開始派工」漏判
    prompt="$(printf '%s' "${prompt}" | sed -e 's/^[[:space:]]*//')"
    [ -n "${prompt}" ] || exit 0
    # slash command＝「/名稱」後接空白或結尾；/Users/x 這類以絕對路徑開頭的訊息不算
    # 先用參數展開取第一行再比對、不經 pipe：pipefail 下 printf | head 遇到長訊息會被 SIGPIPE 中斷而誤判
    first_line="${prompt%%$'\n'*}"
    if [[ "${first_line}" =~ ^/[A-Za-z][A-Za-z0-9:_-]*([[:space:]]|$) ]]; then
      :
    else
      case "${prompt}" in
        開始派工*|不要派工*|先放著*) ;;
        *) printf '📋 新任務先交需求卡，格式見 %s\n' "${CARD}" ;;
      esac
    fi
    lang_reminder
    ;;
esac
exit 0
