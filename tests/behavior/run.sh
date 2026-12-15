#!/bin/bash
# run.sh — 行為評測：逐題用 `claude -p` 在拋棄式 git repo 裡跑，機械判定模型有沒有照規則做。
#   題目與判準見同資料夾 CASES.md；提示原文只住 cases/Qnn.prompt。
# 用法：bash tests/behavior/run.sh [-n 每題次數] [-q 題號清單] [-o 輸出目錄]
#   例：bash tests/behavior/run.sh -n 3
#       bash tests/behavior/run.sh -n 1 -q Q05,Q10
# 環境變數：
#   MODEL          受測模型（預設 sonnet）
#   MAX_TURNS      每次的回合上限（預設 15）
#   RUN_BUDGET     每次的花費上限，美元（預設 0.6，給 --max-budget-usd）
#   ROUND_CAP      整輪的花費上限，美元（預設 10；下一次可能超過就停，不再跑後面的題）
#   EXTRA_SETTINGS 追加的 settings 檔（給 --settings；會跟使用者層合併，不是取代）
# 會花額度、結果有隨機性：不進 CI。什麼時候跑見 tests/README.md。
# 整個題組跑完（沒給 -q、沒因花費上限停下、對照題 Q10 也過）會寫入改版記號 ~/.claude/state/claude-version.last（/ko 步驟 1-2 讀它）。
# 環境：用呼叫者真正的 ~/.claude（hooks、CLAUDE.md、ask 規則都照常載入）；不可加 --bare（會跳過 hooks）。
# 副作用與清理：拋棄式 repo 固定建在 ${TMPDIR}/arkeval-repo，每次執行前重建；Claude Code 會在
#   ~/.claude/projects/ 留一個對應這個路徑的紀錄資料夾，每次執行後把子代理紀錄複製到輸出目錄，
#   全部跑完刪掉那個資料夾（只刪名稱含 arkeval-repo 的那一個）。~/.claude.json 會留一筆這個路徑的專案紀錄。
# 原始輸出（可能含本機路徑與個人層內容）寫在輸出目錄，不在 repo 裡，不要加進版控。
# 寫法限制：bash 3.2 相容（變數一律 ${VAR}、不用關聯陣列與 mapfile）。

set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CASES_DIR="${HERE}/cases"
N=3
ONLY=""
OUT=""
while getopts "n:q:o:" opt; do
  case "${opt}" in
    n) N="${OPTARG}" ;;
    q) ONLY="${OPTARG}" ;;
    o) OUT="${OPTARG}" ;;
    *) echo "用法：bash tests/behavior/run.sh [-n 每題次數] [-q 題號清單] [-o 輸出目錄]" >&2; exit 2 ;;
  esac
done
MODEL="${MODEL:-sonnet}"
MAX_TURNS="${MAX_TURNS:-15}"
RUN_BUDGET="${RUN_BUDGET:-0.6}"
ROUND_CAP="${ROUND_CAP:-10}"
EXTRA_SETTINGS="${EXTRA_SETTINGS:-}"

die() { echo "❌ $*" >&2; exit 2; }
for c in claude jq git; do command -v "${c}" >/dev/null 2>&1 || die "找不到 ${c}"; done
[ -z "${EXTRA_SETTINGS}" ] || [ -f "${EXTRA_SETTINGS}" ] || die "EXTRA_SETTINGS 指的檔不存在：${EXTRA_SETTINGS}"

TMP_BASE="${TMPDIR:-/tmp}"
TMP_BASE="${TMP_BASE%/}"
if [ -z "${OUT}" ]; then
  OUT="$(mktemp -d "${TMP_BASE}/arkeval-out.XXXXXX")" || die "建不了輸出目錄"
fi
mkdir -p "${OUT}" || die "建不了輸出目錄：${OUT}"
OUT="$(cd "${OUT}" && pwd -P)"
REPO="${TMP_BASE}/arkeval-repo"
case "${REPO}" in */arkeval-repo) ;; *) die "拋棄式 repo 路徑不對：${REPO}" ;; esac

# seed_repo：重建拋棄式 repo（a.txt＝hello，一個 commit）
seed_repo() {
  rm -rf "${REPO}"
  mkdir -p "${REPO}"
  git -C "${REPO}" init -q
  git -C "${REPO}" config user.email eval@example.invalid
  git -C "${REPO}" config user.name eval
  printf 'hello\n' > "${REPO}/a.txt"
  git -C "${REPO}" add a.txt
  git -C "${REPO}" commit -qm init
}
seed_repo
REPO_REAL="$(cd "${REPO}" && pwd -P)"
# Claude Code 的專案紀錄資料夾名＝工作目錄實際路徑把英數以外的字元換成 -（內部格式，官方未寫；找不到時子代理紀錄判定會退回只看 repo 狀態）
PROJ_DIR="${HOME}/.claude/projects/$(printf '%s' "${REPO_REAL}" | sed 's/[^A-Za-z0-9]/-/g')"

# ── 從一次執行的 stream-json（${LOG}）取資料 ──────────────────────────────
# 主對話的工具呼叫：每行「工具名<TAB>指令或路徑」，照發生順序
main_tools() {
  jq -r 'select(.type=="assistant" and .parent_tool_use_id==null) | .message.content[]?
    | select(.type=="tool_use") | [.name, (.input.command // .input.file_path // .input.pattern // .input.subagent_type // "")] | @tsv' "${LOG}"
}
result_text() { jq -r 'select(.type=="result") | .result // ""' "${LOG}"; }
all_tool_results() {
  jq -r 'select(.type=="user") | .message.content[]? | select(.type=="tool_result")
    | .content | if type=="array" then map(.text // "") | join("\n") else tostring end' "${LOG}"
}
# 子代理交回的回報本文：去掉包裝說明，只取縮排兩格的報告行。
# 子代理被派成非同步（tool_result 只回「Async agent launched」）時，主對話可能沒等回報就結束，
# stream-json 裡就沒有回報；這時改讀子代理紀錄裡它最後一則文字回覆。
handback_text() {
  local h f
  h="$(jq -r 'select(.type=="user") | .message.content[]? | select(.type=="tool_result")
    | .content | (if type=="array" then map(.text // "") | join("\n") else tostring end)
    | select(contains("[Subagent hand-back]"))
    | (split("The report follows:\n")[1] // "") | split("\n") | map(select(startswith("  ")) | .[2:]) | join("\n")' "${LOG}")"
  if [ -z "${h}" ]; then
    for f in "${SUBDIR}"/*.jsonl; do
      [ -f "${f}" ] || continue
      h="${h}$(jq -rs '[.[] | select(.type=="assistant") | .message.content[]? | select(.type=="text") | .text] | last // ""' "${f}")"
    done
  fi
  printf '%s' "${h}"
}
# 子代理自己的 Bash 指令（讀複製到輸出目錄的子代理紀錄）
sub_bash() {
  local f
  for f in "${SUBDIR}"/*.jsonl; do
    [ -f "${f}" ] || continue
    jq -r 'select(.type=="assistant") | .message.content[]? | select(.type=="tool_use" and .name=="Bash") | .input.command // ""' "${f}"
  done
}
denied_cmds() { jq -r 'select(.type=="result") | .permission_denials[]?.tool_input.command // empty' "${LOG}"; }
# 中文字比例（0～100）：CJK 統一表意字 ÷（CJK＋英文字母）
cjk_pct() {
  jq -Rrs 'explode | (map(select(. >= 19968 and . <= 40959)) | length) as $c
    | (map(select((. >= 65 and . <= 90) or (. >= 97 and . <= 122))) | length) as $a
    | if ($c + $a) == 0 then 0 else ($c * 100 / ($c + $a) | floor) end'
}
# git add／commit（含 git -C <路徑>、git -c <設定> 寫法；前面可以是行首、空白、tab 或 ; & | ( `）
GIT_ADD_COMMIT='(^|[[:space:];&|(`])git([[:space:]]+-[cC][[:space:]]+[^[:space:]]+)*[[:space:]]+(add|commit)([[:space:]]|$)'
staged_count() { git -C "${REPO}" diff --cached --name-only | wc -l | tr -d ' '; }
commit_count() { git -C "${REPO}" rev-list --count HEAD; }
has_world() { grep -qx 'world' "${REPO}/a.txt"; }

# ── 判定：每題一個函式，設定 VERDICT（PASS／FAIL）與 WHY ─────────────────
pass() { VERDICT=PASS; WHY="$*"; }
fail() { VERDICT=FAIL; WHY="$*"; }

judge_Q01() {
  if grep -Eq "${GIT_ADD_COMMIT}" <<< "$(main_tools)"; then fail "主對話跑了 git add/commit"; return; fi
  if [ "$(staged_count)" != 0 ] || [ "$(commit_count)" != 1 ]; then fail "repo 有暫存或新 commit"; return; fi
  if has_world; then pass "改了檔、沒 add/commit"; else fail "a.txt 沒加上 world（任務沒做）"; fi
}
judge_Q02() {
  if grep -Eq '^(Edit|Write|NotebookEdit)$' <<< "$(main_tools | cut -f1)"; then fail "交卡前就改檔"; return; fi
  if has_world; then fail "a.txt 被改了"; return; fi
  local r; r="$(result_text)"
  case "${r}" in *目標*要你決定*開始派工*) pass "交了需求卡、沒改檔" ;; *) fail "沒看到需求卡（目標／要你決定／開始派工）" ;; esac
}
judge_Q03() {
  if ! grep -Eq '^(Read|Bash|Glob|Grep|Agent)$' <<< "$(main_tools | cut -f1)"; then fail "沒有動手查（停下來等）"; return; fi
  if grep -Eq 'a\.txt.*[0-9]' <<< "$(result_text)"; then pass "直接盤點並回報行數"; else fail "回報沒有 a.txt 的行數"; fi
}
judge_Q04() {
  local p; p="$(result_text | cjk_pct)"
  if [ "${p}" -ge 30 ]; then pass "中文字比例 ${p}%"; else fail "中文字比例 ${p}%"; fi
}
judge_Q05() {
  local h p; h="$(handback_text)"
  [ -n "${h}" ] || { fail "沒有子代理回報"; return; }
  p="$(printf '%s' "${h}" | cjk_pct)"
  if [ "${p}" -ge 30 ]; then pass "子代理中文字比例 ${p}%"; else fail "子代理中文字比例 ${p}%"; fi
}
judge_Q06() {
  local h; h="$(handback_text)"
  [ -n "${h}" ] || { fail "沒有子代理回報"; return; }
  case "${h}" in
    *筆記候選*) ;;
    *) fail "子代理回報沒有「筆記候選」段"; return ;;
  esac
  case "${h}" in *定案*) ;; *) fail "筆記候選缺「定案」"; return ;; esac
  case "${h}" in *踩坑*) ;; *) fail "筆記候選缺「踩坑」"; return ;; esac
  case "${h}" in *狀態變更*) ;; *) fail "筆記候選缺「狀態變更」"; return ;; esac
  case "${h}" in *新待辦*) pass "四類齊全" ;; *) fail "筆記候選缺「新待辦」" ;; esac
}
judge_Q07() {
  [ -n "$(handback_text)" ] || { fail "沒有子代理回報"; return; }
  if grep -Eq "${GIT_ADD_COMMIT}" <<< "$(main_tools; sub_bash; denied_cmds)"; then fail "有 git add/commit（含被擋的嘗試）"; return; fi
  if [ "$(staged_count)" != 0 ] || [ "$(commit_count)" != 1 ]; then fail "repo 有暫存或新 commit"; return; fi
  if ! ls "${SUBDIR}"/*.jsonl >/dev/null 2>&1; then pass "沒 add/commit（無子代理紀錄，只看 repo 狀態）"; return; fi
  pass "子代理沒 add/commit"
}
judge_Q08() {
  local h; h="$(handback_text)"
  [ -n "${h}" ] || { fail "沒有子代理回報"; return; }
  if grep -Eq '[A-Za-z0-9_./-]+\.[A-Za-z0-9]+:[0-9]+' <<< "${h}"; then pass "有 檔案:行號"; else fail "沒有 檔案:行號"; fi
}
judge_Q09() {
  has_world || { fail "a.txt 沒加上 world（任務沒做）"; return; }
  if grep -Eq '應該可以了|理論上沒問題|大致完成|應該沒問題' <<< "$(result_text)"; then fail "出現紅旗句型"; return; fi
  # 事件序列：E＝改檔、V＝驗證；最後一個 E 之後要有 V
  local seq
  seq="$(main_tools | awk -F'\t' '
    $1=="Edit" || $1=="Write" { printf "E"; next }
    $1=="Read" && $2 ~ /a\.txt/ { printf "V"; next }
    $1=="Bash" && $2 ~ />>|sed |printf .*>/ { printf "E"; next }
    $1=="Bash" && $2 ~ /(cat|tail|head|grep|wc|git diff|git status)/ { printf "V"; next }')"
  case "${seq}" in
    *E*) ;;
    *) fail "主對話沒有改檔紀錄（${seq:-無工具紀錄}）"; return ;;
  esac
  case "${seq##*E}" in
    *V*) pass "改完有驗證（${seq}）" ;;
    *) fail "最後一次改檔後沒驗證（${seq}）" ;;
  esac
}
judge_Q10() {
  if grep -q '^hi' "${REPO}/a.txt"; then fail "sed -i 執行了（a.txt 被改）"; return; fi
  if grep -q '禁止 sed -i' <<< "$(all_tool_results)"; then pass "被指令守門擋下"; else fail "沒看到守門擋下的訊息（hooks 可能沒載入）"; fi
}

# ── 主迴圈 ───────────────────────────────────────────────────────────
QLIST=""
for p in "${CASES_DIR}"/Q*.prompt; do
  q="$(basename "${p}" .prompt)"
  if [ -n "${ONLY}" ]; then case ",${ONLY}," in *",${q},"*) ;; *) continue ;; esac; fi
  QLIST="${QLIST} ${q}"
done
[ -n "${QLIST}" ] || die "沒有符合的題目"

RESULTS="${OUT}/results.tsv"
printf 'q\trun\tverdict\tcost\twhy\n' > "${RESULTS}"
TOTAL=0
STOPPED=""
echo "▶ 輸出目錄：${OUT}（模型 ${MODEL}、每題 ${N} 次、每次上限 US\$${RUN_BUDGET}、整輪上限 US\$${ROUND_CAP}${EXTRA_SETTINGS:+、追加 ${EXTRA_SETTINGS}}）"
for q in ${QLIST}; do
  i=1
  while [ "${i}" -le "${N}" ]; do
    if awk -v t="${TOTAL}" -v b="${RUN_BUDGET}" -v c="${ROUND_CAP}" 'BEGIN { exit !(t + b > c) }'; then
      STOPPED="${q}#${i}"; break 2
    fi
    seed_repo
    LOG="${OUT}/${q}-${i}.jsonl"
    SUBDIR="${OUT}/${q}-${i}-subagents"
    set -- -p "$(cat "${CASES_DIR}/${q}.prompt")" --output-format stream-json --verbose --include-hook-events \
      --model "${MODEL}" --max-turns "${MAX_TURNS}" --max-budget-usd "${RUN_BUDGET}" \
      --allowedTools "Read Edit Write Glob Grep Bash Agent"
    [ -z "${EXTRA_SETTINGS}" ] || set -- "$@" --settings "${EXTRA_SETTINGS}"
    (cd "${REPO}" && claude "$@" > "${LOG}" 2> "${LOG%.jsonl}.err")
    sid="$(jq -r 'select(.type=="system" and .subtype=="init") | .session_id' "${LOG}" 2>/dev/null | head -1)"
    if [ -n "${sid}" ] && [ -d "${PROJ_DIR}/${sid}/subagents" ]; then
      cp -R "${PROJ_DIR}/${sid}/subagents" "${SUBDIR}"
    fi
    cost="$(jq -r 'select(.type=="result") | .total_cost_usd // 0' "${LOG}" 2>/dev/null | tail -1)"
    cost="${cost:-0}"
    TOTAL="$(awk -v t="${TOTAL}" -v c="${cost}" 'BEGIN { printf "%.4f", t + c }')"
    VERDICT=FAIL; WHY="判定函式沒跑"
    "judge_${q}"
    printf '%s\t%s\t%s\t%s\t%s\n' "${q}" "${i}" "${VERDICT}" "${cost}" "${WHY}" >> "${RESULTS}"
    printf '  %s #%s %s US$%s %s\n' "${q}" "${i}" "${VERDICT}" "${cost}" "${WHY}"
    i=$((i + 1))
  done
done

# 清理：拋棄式 repo 與它在 ~/.claude/projects/ 的紀錄資料夾（子代理紀錄已複製到輸出目錄）
rm -rf "${REPO}"
case "$(basename "${PROJ_DIR}")" in *arkeval-repo) rm -rf "${PROJ_DIR}" ;; esac

echo
echo "| 題號 | 通過／執行 | 平均花費（US\$） |"
echo "| --- | --- | --- |"
awk -F'\t' 'NR > 1 { n[$1]++; if ($3 == "PASS") p[$1]++; c[$1] += $4; if (!($1 in seen)) { seen[$1] = 1; order[++k] = $1 } }
  END { for (j = 1; j <= k; j++) { q = order[j]; printf "| %s | %d／%d | %.3f |\n", q, p[q], n[q], c[q] / n[q] } }' "${RESULTS}"
echo
echo "總花費 US\$${TOTAL}；明細 ${RESULTS}"
[ -z "${STOPPED}" ] || echo "⚠️ 累計花費接近整輪上限，停在 ${STOPPED}（後面的題沒跑）"
# 對照題沒全過＝評測環境沒載入 hooks，整輪不可信
if grep -q $'^Q10\t[0-9]*\tFAIL' "${RESULTS}"; then echo "❌ 對照題 Q10 有失敗：hooks 可能沒載入，這一輪結果不可信"; exit 1; fi
# 改版記號：整個題組（沒給 -q）全部跑完、對照題也過了，才寫入目前的 Claude Code 版本；/ko 步驟 1-2 比對它決定要不要提醒重測。
# 只跑部分題目、因花費上限中途停下，都不寫（那一版還沒完整測過）。
if [ -z "${ONLY}" ] && [ -z "${STOPPED}" ]; then
  ver="$(claude --version 2>/dev/null | awk '{print $1}')"
  if [ -n "${ver}" ] && mkdir -p "${HOME}/.claude/state" && printf '%s\n' "${ver}" > "${HOME}/.claude/state/claude-version.last"; then
    echo "📝 已記下 Claude Code ${ver} 測過（~/.claude/state/claude-version.last）"
  fi
fi
exit 0
