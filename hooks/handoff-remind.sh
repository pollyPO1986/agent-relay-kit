#!/bin/bash
# handoff-remind.sh — Claude Code `SessionStart` hook（matcher compact）。
#
# 用途：context 壓縮後 session 重啟時，若該專案筆記目錄有 HANDOFF.md，往 stdout 印一行純文字
#   （SessionStart 的 plain-text stdout 會注入模型 context），提醒模型先 Read HANDOFF 並回報開工摘要，
#   人工段優先、自動快照段（handoff-autosnapshot.sh 剛寫入的 compact_summary）次之。
# 觸發事件：SessionStart，matcher `compact`（stdin JSON 的 source=compact）。
# 三跳判準與靜默理由：見同目錄 handoff-locate.sh 檔頭（共用邏輯住那裡，本檔不重複）。
#   找不到 HANDOFF＝exit 0 無輸出（沒接筆記模組的專案不該被塞提醒）。
# 測試：HANDOFF_OVERRIDE=<測試檔> 可改定位結果（見 handoff-locate.sh）。
# bash 3.2 相容；依賴 jq。

set -euo pipefail
trap 'exit 0' ERR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=handoff-locate.sh
. "${SCRIPT_DIR}/handoff-locate.sh"

command -v jq >/dev/null 2>&1 || exit 0

input="$(cat)"
[ -n "${input}" ] || exit 0

cwd="$(printf '%s' "${input}" | jq -r '.cwd // ""' 2>/dev/null)" || exit 0
session_id="$(printf '%s' "${input}" | jq -r '.session_id // ""' 2>/dev/null)" || session_id=""
short_session="$(printf '%s' "${session_id}" | cut -c1-8)"

HANDOFF=""
locate_handoff "${cwd}" || exit 0

printf '⚙️ context 剛壓縮過。繼續前先用 Read 讀 %s 並回報開工摘要（人工段優先、自動快照段次之；格式權威 COLLABORATION_PROTOCOLS §3）。\n' "${HANDOFF}"
# 自動快照槽是所有 session 共用的，只留最新一份：別的窗後來壓縮過，就會蓋掉本窗的摘要
if [ -n "${short_session}" ]; then
  printf '⚠️ 自動快照段只留最新一份、所有視窗共用：核對它的 session= 是否為本窗的 %s，不同就只當參考，不要當成本窗的進度。\n' "${short_session}"
fi
exit 0
