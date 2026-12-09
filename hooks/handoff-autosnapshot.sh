#!/bin/bash
# handoff-autosnapshot.sh — Claude Code `PostCompact` hook（matcher manual|auto）。
#
# 用途：context 壓縮完成後，把 hook stdin JSON 的 `compact_summary`（壓縮後摘要全文）寫進
#   該專案筆記目錄 HANDOFF.md 的「⚙️ 自動快照」段（`<!-- handoff:auto:start -->`…`<!-- handoff:auto:end -->` 之間），
#   整段覆蓋、只留最新一份。人工段（handoff:manual）與其他任何位元一律不動。
#   寫入格式（權威＝hooks/README.md §3；HANDOFF 整體格式才是 rules/COLLABORATION_PROTOCOLS.md §3）：
#     > 自動快照：<ISO 時間>・trigger=<manual|auto>・session=<session_id 前 8 碼>
#     （空一行）
#     <compact_summary 全文>
# 觸發事件：PostCompact（壓縮後；stdout 不進 context、無 decision control）。
# 三跳判準與靜默理由：見同目錄 handoff-locate.sh 檔頭（共用邏輯住那裡，本檔不重複）。
#   補充：auto 標記缺任一個、compact_summary 為空、暫存檔寫入失敗，皆靜默 exit 0——
#   hook 失敗不該讓壓縮流程看起來出錯；需要時手動 /compact 一次驗收即可。
# 原子性：先寫暫存檔再 mv 覆蓋，避免 HANDOFF.md 被截成半檔。HANDOFF.md 是 symlink 時寫到連結目標、
#   並保留原檔權限（mktemp 預設 600）。
# 安全性：auto 標記必須獨佔一行才算（grep 計數與 perl 替換同一判準）；摘要內出現的 handoff 標記會被改寫成
#   handoff-quoted，避免摘要文字本身變成標記。
# 測試：HANDOFF_TEST_MODE=1 加 HANDOFF_OVERRIDE=<測試檔> 可改寫入目標（見 handoff-locate.sh），不要對真 HANDOFF 跑寫入測試。
# bash 3.2 相容；依賴 jq、perl（macOS 內建）。

set -euo pipefail
trap 'exit 0' ERR

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=handoff-locate.sh
. "${SCRIPT_DIR}/handoff-locate.sh"

command -v jq >/dev/null 2>&1 || exit 0
command -v perl >/dev/null 2>&1 || exit 0

input="$(cat)"
[ -n "${input}" ] || exit 0

cwd="$(printf '%s' "${input}" | jq -r '.cwd // ""' 2>/dev/null)" || exit 0
trigger="$(printf '%s' "${input}" | jq -r '.trigger // "unknown"' 2>/dev/null)" || exit 0
session_id="$(printf '%s' "${input}" | jq -r '.session_id // ""' 2>/dev/null)" || exit 0
summary="$(printf '%s' "${input}" | jq -r '.compact_summary // ""' 2>/dev/null)" || exit 0
[ -n "${summary}" ] || exit 0

HANDOFF=""
locate_handoff "${cwd}" || exit 0

# 兩個 auto 標記都要在（各恰好一次），否則不動檔
[ "$(grep -c '^<!-- handoff:auto:start -->$' "${HANDOFF}")" = "1" ] || exit 0
[ "$(grep -c '^<!-- handoff:auto:end -->$' "${HANDOFF}")" = "1" ] || exit 0

stamp="$(date '+%Y-%m-%dT%H:%M:%S%z')"
short_session="$(printf '%s' "${session_id}" | cut -c1-8)"

# HANDOFF 可能是 symlink（筆記目錄佈署成連結時）：寫到真實檔，mv 才不會把連結換成真檔
real_handoff="$(perl -MCwd -e 'print Cwd::abs_path($ARGV[0])' "${HANDOFF}")" || exit 0
[ -n "${real_handoff}" ] && [ -f "${real_handoff}" ] || exit 0
# 記下原本權限：mktemp 建的暫存檔是 600，mv 過去會把 HANDOFF 權限一起改掉
orig_mode="$(perl -e 'printf "%o", (stat $ARGV[0])[2] & 07777' "${real_handoff}")" || exit 0

handoff_dir="$(dirname "${real_handoff}")"
block_file="$(mktemp "${handoff_dir}/.handoff-auto.XXXXXX")" || exit 0
tmp_file="$(mktemp "${handoff_dir}/.handoff-tmp.XXXXXX")" || exit 0
trap 'rm -f "${block_file}" "${tmp_file}"; exit 0' EXIT ERR

{
  printf '> 自動快照：%s・trigger=%s・session=%s\n' "${stamp}" "${trigger}" "${short_session}"
  printf '\n'
  # 摘要裡若引用了 handoff 標記（例：討論本 hook 的 session），改寫成無效標記，
  # 否則下次標記計數變 2，快照就永久停更
  printf '%s\n' "${summary}" | sed -e 's/<!-- handoff:/<!-- handoff-quoted:/g'
} > "${block_file}"

# 只替換 auto 兩標記之間的內容；標記必須獨佔一行（^…$，/m），與上方 grep 計數的判準一致。
# 其餘位元原樣（slurp 模式、不加不減換行）
BLK="${block_file}" perl -0777 -pe '
  BEGIN { open(my $f, "<", $ENV{BLK}) or exit 0; local $/; $b = <$f>; close($f); }
  s/^(<!-- handoff:auto:start -->\n).*?^(<!-- handoff:auto:end -->)$/$1 . $b . $2/sme;
' "${real_handoff}" > "${tmp_file}"

[ -s "${tmp_file}" ] || exit 0
chmod "${orig_mode}" "${tmp_file}" 2>/dev/null || true
mv -f "${tmp_file}" "${real_handoff}"
rm -f "${block_file}"
trap - EXIT ERR
exit 0
