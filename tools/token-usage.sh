#!/bin/bash
# token-usage.sh — Claude Code 本機 session 用量盤點（每月例行，見 rules/MAINTENANCE_AND_LETTER.md §一-6）
#
# 用法：bash tools/token-usage.sh [完整週數]
#   預設回看 4 個完整週（週一起算）＋本週至今；例：bash tools/token-usage.sh 8
# 執行紀錄：跑完把當月（YYYY-MM）寫進 ~/.claude/state/token-usage.last；/ko 讀它判斷本月要不要提醒（MAINTENANCE §一-6）。
#
# 資料源：~/.claude/projects/**/*.jsonl（含 subagent 逐字稿）的 assistant usage 欄位，
#         同一 API request（requestId）去重後加總——token 數為實際記錄值。
# 成本：API 牌價「等值」換算（訂閱制內部配額權重無公開資料，此數僅供趨勢與比例參考）。
#       快取寫入依 usage.cache_creation 的 5 分鐘／1 小時細項分開計價（實測：主對話多為 1 小時、
#       subagent 多為 5 分鐘）；舊紀錄沒有細項時整筆算 1 小時（取上界）。Haiku 5.5 依單次請求的 prompt 長度（輸入＋快取讀＋快取寫）
#       判斷是否超過 100,000 token 的高價級。
# 價格表：依完整型號 ID 查價，寫在下方 awk 的 set_price()。來源＝官方定價頁
#         https://platform.claude.com/docs/en/about-claude/pricing （查證 2026-11-20）；官方改價或出新型號時同步更新。
#         表上沒有的型號不計價，結尾會列出來提醒補表。
# 不計價、只提醒的修飾：快速模式（speed=fast，約 2 倍）、限定美國推論（inference_geo=us，1.1 倍）——
#         偵測到就在結尾列出筆數，實際用到時再把倍率加進計算。
# 相依：jq（白名單工具）；macOS date（-v/-j/-r 語法）；時區假設為東半球正時區（無 DST）。

set -u
WEEKS=${1:-4}
PROJ_DIR="${HOME}/.claude/projects"
TMP_RAW=$(mktemp)
trap 'rm -f "${TMP_RAW}"' EXIT

# --- 週界線（本地時間，週一為週首）---
dow=$(date +%u)
this_monday=$(date -v-$((dow - 1))d +%Y-%m-%d)
W0_START=$(date -j -f "%Y-%m-%d %H:%M:%S" "${this_monday} 00:00:00" +%s)
BASE=$((W0_START - WEEKS * 604800))
# 時區位移（秒）：%z 形如 +0800／-0330／+0000，時與分分開算（10# 避免 08、09 被當八進位）
TZ_RAW="$(date +%z)"
TZ_OFF=$(( 10#${TZ_RAW:1:2} * 3600 + 10#${TZ_RAW:3:2} * 60 ))
[ "${TZ_RAW:0:1}" = "-" ] && TZ_OFF=$(( -TZ_OFF ))

# 各 bucket 的顯示標籤（bucket WEEKS ＝ 本週至今）
LABELS=""
i=0
while [ "${i}" -le "${WEEKS}" ]; do
  s=$((BASE + i * 604800))
  lb="$(date -r "${s}" +%m/%d)~$(date -r $((s + 518400)) +%m/%d)"
  [ "${i}" -eq "${WEEKS}" ] && lb="${lb}(本週)"
  LABELS="${LABELS}${lb};"
  i=$((i + 1))
done

# --- 抽取（每筆：時間、request id、型號、未快取入、快取寫 5m、快取寫 1h、快取讀、輸出、速度、推論地區、是否 subagent、檔名）---
find "${PROJ_DIR}" -name "*.jsonl" -newermt "$(date -r "${BASE}" '+%Y-%m-%d %H:%M:%S')" | while IFS= read -r f; do
  case "${f}" in *"/subagents/"*) subflag=1;; *) subflag=0;; esac
  jq -r --arg s "${subflag}" --arg f "$(basename "${f}" .jsonl)" '
    select(.message? and .message.role? == "assistant" and .message.usage?) |
    select(.message.model? and (.message.model | startswith("claude"))) |
    .message.usage as $u |
    ($u.cache_creation_input_tokens // 0) as $cw |
    (if $u.cache_creation? then ($u.cache_creation.ephemeral_5m_input_tokens // 0) else 0 end) as $w5 |
    (if $u.cache_creation? then ($u.cache_creation.ephemeral_1h_input_tokens // 0) else $cw end) as $w1 |
    [ (.timestamp | sub("\\.[0-9]+Z$"; "Z") | fromdate),
      (.requestId // .message.id // .uuid),
      .message.model,
      ($u.input_tokens // 0), $w5, $w1,
      ($u.cache_read_input_tokens // 0),
      ($u.output_tokens // 0),
      ($u.speed // "standard"), ($u.inference_geo // "global"),
      $s, $f ] | @tsv' "${f}" 2>/dev/null
done >> "${TMP_RAW}"

# --- 彙總＋成本 ---
awk -F'\t' -v base="${BASE}" -v nweeks="${WEEKS}" -v tzo="${TZ_OFF}" -v labels="${LABELS}" '
# set_price(型號, prompt 長度)：設定每百萬 token 美元 P_IN／P_W5／P_W1／P_R／P_OUT；表上沒有回傳 0
function set_price(m, plen) {
  if (m ~ /^claude-(fable|mythos)-5-2/)      { P_IN = 8;    P_W5 = 10;    P_W1 = 16;   P_R = 0.20; P_OUT = 40;   return 1 }
  if (m ~ /^claude-(fable|mythos)-5-1/)      { P_IN = 10;   P_W5 = 12.5;  P_W1 = 20;   P_R = 0.25; P_OUT = 50;   return 1 }
  if (m ~ /^claude-(fable|mythos)-5($|-2[0-9]{7})/) { P_IN = 10; P_W5 = 12.5; P_W1 = 20; P_R = 1;   P_OUT = 50;   return 1 }
  if (m ~ /^claude-opus-5-5/)                { P_IN = 4;    P_W5 = 5;     P_W1 = 8;    P_R = 0.20; P_OUT = 20;   return 1 }
  if (m ~ /^claude-opus-(5($|-2[0-9]{7})|4-[5-8])/) { P_IN = 5; P_W5 = 6.25; P_W1 = 10;  P_R = 0.50; P_OUT = 25;   return 1 }
  if (m ~ /^claude-opus-4(-1|-2[0-9]{7}|$)/) { P_IN = 15;   P_W5 = 18.75; P_W1 = 30;   P_R = 1.50; P_OUT = 75;   return 1 }
  if (m ~ /^claude-sonnet-5-5/)              { P_IN = 2;    P_W5 = 2.5;   P_W1 = 4;    P_R = 0.10; P_OUT = 10;   return 1 }
  if (m ~ /^claude-sonnet-5($|-2[0-9]{7})/)  { P_IN = 2;    P_W5 = 2.5;   P_W1 = 4;    P_R = 0.20; P_OUT = 10;   return 1 }
  if (m ~ /^claude-sonnet-4/)                { P_IN = 3;    P_W5 = 3.75;  P_W1 = 6;    P_R = 0.30; P_OUT = 15;   return 1 }
  if (m ~ /^claude-haiku-5-5/) {
    if (plen > 100000)                       { P_IN = 0.50; P_W5 = 0.625; P_W1 = 1;    P_R = 0.05; P_OUT = 2.50; return 1 }
                                               P_IN = 0.10; P_W5 = 0.125; P_W1 = 0.20; P_R = 0.01; P_OUT = 0.50; return 1
  }
  if (m ~ /^claude-haiku-4-5/)               { P_IN = 1;    P_W5 = 1.25;  P_W1 = 2;    P_R = 0.10; P_OUT = 5;    return 1 }
  return 0
}
function fmt_m(x) { return sprintf("%.2fM", x / 1000000) }
{
  ts = $1; id = $2
  if (ts < base) next
  if (id in seen) next          # 同一 request 多行（多 content block）只計一次
  seen[id] = 1
  bkt = int((ts - base) / 604800); if (bkt > nweeks) bkt = nweeks
  model = $3
  key = bkt "|" model
  msg[key]++; tin[key] += $4; tcw[key] += $5 + $6; tcr[key] += $7; tout[key] += $8
  if (set_price(model, $4 + $5 + $6 + $7))
    cost[key] += ($4 * P_IN + $5 * P_W5 + $6 * P_W1 + $7 * P_R + $8 * P_OUT) / 1000000
  else
    unpriced[model] += 1
  if ($9 == "fast") nfast++
  if ($10 == "us") nus++
  day = int((ts + tzo) / 86400); days[bkt "|" day] = 1
  if ($12 ~ /^agent-/) asess[bkt "|" $12] = 1; else msess[bkt "|" $12] = 1
}
END {
  split(labels, LB, ";")
  printf "%-18s %-26s %8s %10s %10s %10s %10s %10s\n", "週", "模型", "回應數", "輸出tok", "快取讀", "快取寫", "未快取入", "等值USD"
  for (b = 0; b <= nweeks; b++) {
    wcost = 0
    for (k in msg) {
      split(k, K, "|"); if (K[1] != b) continue
      wcost += cost[k]
      printf "%-18s %-26s %8d %10s %10s %10s %10s %10.1f\n", LB[b + 1], K[2], msg[k], fmt_m(tout[k]), fmt_m(tcr[k]), fmt_m(tcw[k]), fmt_m(tin[k]), cost[k]
    }
    nd = 0; for (k in days)  { split(k, K, "|"); if (K[1] == b) nd++ }
    nm = 0; for (k in msess) { split(k, K, "|"); if (K[1] == b) nm++ }
    na = 0; for (k in asess) { split(k, K, "|"); if (K[1] == b) na++ }
    if (nd > 0)
      printf "%-18s %-26s 活躍 %d 天｜主 session %d｜subagent %d｜約 $%.0f（$%.0f/活躍日）\n\n", LB[b + 1], "── 小計", nd, nm, na, wcost, wcost / nd
    else
      printf "%-18s %-26s （無活動）\n\n", LB[b + 1], "── 小計"
  }
  for (m in unpriced) printf "⚠️  價格表沒有這個型號、未計價：%s（%d 筆）——到官方定價頁查價後補進 set_price()\n", m, unpriced[m]
  if (nfast > 0) printf "⚠️  有 %d 筆快速模式（speed=fast），上表未加快速模式倍率（約 2 倍）\n", nfast
  if (nus > 0)   printf "⚠️  有 %d 筆限定美國推論（inference_geo=us），上表未加 1.1 倍\n", nus
}' "${TMP_RAW}" || exit 1

# --- 執行紀錄：本月已盤點（/ko 讀這個檔決定要不要提醒）---
STATE_DIR="${HOME}/.claude/state"
mkdir -p "${STATE_DIR}" && date +%Y-%m > "${STATE_DIR}/token-usage.last"
