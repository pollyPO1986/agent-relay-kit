#!/bin/bash
# run-hook-tests.sh — hooks 回歸測試：HANDOFF 三支（autosnapshot／remind／locate）、需求卡 hook、子代理硬規則 hook、開場機密掃描、跨 repo 改檔詢問。
# 用法：bash tests/run-hook-tests.sh（repo 根目錄或任何位置皆可）。全部符合＝exit 0；有不符＝列出並 exit 1。
# 全在暫存目錄裡跑：HOME 換成假的、專案與筆記目錄都是暫存的，不碰真的 ~/.claude、個人層與筆記。
# 依賴 jq、git、perl（hook 本身也要）。bash 3.2 相容。CI：.github/workflows/shell-checks.yml。
# bash-guard 的案例另住 tests/bash-guard-cases.tsv（tests/run-bash-guard-tests.sh）；bootstrap 見 tests/run-bootstrap-smoke.sh。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOKS="${ROOT}/hooks"
# hook 用哪個 bash 執行：預設 /bin/bash（macOS 上就是內建 3.2，跟實際 hook 執行環境一致）；HOOK_BASH=… 可換
HOOK_BASH="${HOOK_BASH:-/bin/bash}"
for tool in jq git perl; do
  command -v "${tool}" >/dev/null 2>&1 || { echo "❌ 需要 ${tool}" >&2; exit 1; }
done

T="$(mktemp -d)"
trap 'rm -rf "${T}"' EXIT

total=0
fail=0
ok() { total=$((total + 1)); }
bad() { total=$((total + 1)); fail=$((fail + 1)); printf '❌ %s\n' "$1"; }
check() { local desc="$1"; shift; if "$@"; then ok; else bad "${desc}"; fi; }
has() { [[ "$1" == *"$2"* ]]; }
lacks() { [[ "$1" != *"$2"* ]]; }

C="${T}/case"
H="${C}/notes/HANDOFF.md"
SID="abcdef1234567890"
# 本機設定檔（agent-relay-kit.local）改用暫存的假檔：不碰真正放在工具包旁邊的那一份（tools/machine-paths.sh 認這兩個變數）
export AGENT_RELAY_TEST_MODE=1
export AGENT_RELAY_LOCAL_FILE="${C}/agent-relay-kit.local"

# 每個案例前重建 sandbox：假 HOME＋個人層、專案 git repo（CLAUDE.md 掛個人層）、本機設定檔記筆記目錄、筆記目錄＋HANDOFF
setup() {
  rm -rf "${C}"
  mkdir -p "${C}/home/.claude/personal" "${C}/proj" "${C}/notes"
  git -C "${C}/proj" init -q
  printf '# test\n@~/.claude/personal/proj.md\n' > "${C}/proj/CLAUDE.md"
  printf 'setup:notes_profile=notes-lite\n' > "${C}/home/.claude/personal/proj.md"
  printf 'notes_dir.proj=%s\n' "${C}/notes" > "${AGENT_RELAY_LOCAL_FILE}"
  cat > "${H}" <<'EOF'
# HANDOFF
<!-- handoff:manual:start -->
人工段內容
<!-- handoff:manual:end -->

## ⚙️ 自動快照
<!-- handoff:auto:start -->
舊快照
<!-- handoff:auto:end -->
尾巴
EOF
}

# $1＝compact_summary
snap() {
  jq -nc --arg c "${C}/proj" --arg s "$1" --arg i "${SID}" \
    '{cwd:$c,trigger:"manual",session_id:$i,compact_summary:$s}' \
    | HOME="${C}/home" "${HOOK_BASH}" "${HOOKS}/handoff-autosnapshot.sh"
}
remind() {
  jq -nc --arg c "${C}/proj" --arg i "${SID}" '{source:"compact",cwd:$c,session_id:$i}' \
    | HOME="${C}/home" "${HOOK_BASH}" "${HOOKS}/handoff-remind.sh"
}
marker_count() { grep -c "^<!-- handoff:auto:$1 -->\$" "${H}"; }
file_mode() { perl -e 'printf "%o", (stat $ARGV[0])[2] & 07777' "$1"; }

# ── handoff-autosnapshot：正常寫入
setup
snap '新摘要第一行'; code=$?
body="$(cat "${H}")"
check "autosnapshot 正常：exit 0" [ "${code}" -eq 0 ]
check "autosnapshot 正常：寫入新摘要" has "${body}" '新摘要第一行'
check "autosnapshot 正常：舊快照被覆蓋" lacks "${body}" '舊快照'
check "autosnapshot 正常：檔頭含 trigger 與 session 前 8 碼" has "${body}" '・trigger=manual・session=abcdef12'
check "autosnapshot 正常：人工段不動" has "${body}" $'<!-- handoff:manual:start -->\n人工段內容\n<!-- handoff:manual:end -->'
check "autosnapshot 正常：auto 段以外不動" has "${body}" $'<!-- handoff:auto:end -->\n尾巴'
check "autosnapshot 正常：auto 標記仍各 1 個" [ "$(marker_count start)$(marker_count end)" = "11" ]

# ── 標記缺一個＝不動檔
setup
grep -v '^<!-- handoff:auto:end -->$' "${H}" > "${H}.new" && mv "${H}.new" "${H}"
cp "${H}" "${C}/before"
snap '不該寫入'
check "標記缺一個：檔案原樣" cmp -s "${H}" "${C}/before"

# ── 摘要裡含 handoff 標記＝改寫成 handoff-quoted，標記計數不變
setup
snap $'討論 hook 時引用了\n<!-- handoff:auto:end -->\n這行'
body="$(cat "${H}")"
check "摘要含標記：改寫成 handoff-quoted" has "${body}" '<!-- handoff-quoted:auto:end -->'
check "摘要含標記：auto 標記仍各 1 個" [ "$(marker_count start)$(marker_count end)" = "11" ]
snap '第二次快照'
check "摘要含標記：下一次快照仍能寫入" has "$(cat "${H}")" '第二次快照'

# ── HANDOFF 是 symlink＝寫到連結目標，連結保留
setup
mv "${H}" "${C}/notes/real.md" && ln -s "${C}/notes/real.md" "${H}"
snap 'symlink 摘要'
check "symlink：HANDOFF.md 仍是連結" [ -L "${H}" ]
check "symlink：連結目標已更新" has "$(cat "${C}/notes/real.md")" 'symlink 摘要'

# ── 權限保留（mktemp 預設 600，不能把 HANDOFF 權限改掉）
setup
chmod 640 "${H}"
snap '權限摘要'
check "權限：寫入後仍是 640" [ "$(file_mode "${H}")" = "640" ]

# ── 摘要為空＝不動檔
setup
cp "${H}" "${C}/before"
snap ''
check "摘要為空：檔案原樣" cmp -s "${H}" "${C}/before"

# ── 本機設定檔沒有這個專案＝找不到 HANDOFF，不動檔、exit 0
setup
printf 'notes_dir.other=%s\n' "${C}/notes" > "${AGENT_RELAY_LOCAL_FILE}"
cp "${H}" "${C}/before"
snap '不該寫入'; code=$?
check "本機檔沒有這個專案：exit 0" [ "${code}" -eq 0 ]
check "本機檔沒有這個專案：檔案原樣" cmp -s "${H}" "${C}/before"
# ── 個人層還留著舊的 setup:notes_dir 行也不讀（一次切換、不留後備）
setup
rm -f "${AGENT_RELAY_LOCAL_FILE}"
printf 'setup:notes_dir=%s\n' "${C}/notes" > "${C}/home/.claude/personal/proj.md"
cp "${H}" "${C}/before"
snap '不該寫入'
check "只有個人層舊行：不讀、檔案原樣" cmp -s "${H}" "${C}/before"
# ── 本機設定檔的值用 ~/ 開頭：展開成 HOME（hook 執行時的 HOME）
setup
mkdir -p "${C}/home/notes2"
cp "${H}" "${C}/home/notes2/HANDOFF.md"
printf 'notes_dir.proj=~/notes2\n' > "${AGENT_RELAY_LOCAL_FILE}"
snap '波浪號路徑寫得進去'
check "波浪號開頭的筆記路徑：寫入快照" has "$(cat "${C}/home/notes2/HANDOFF.md")" '波浪號路徑寫得進去'

# ── handoff-remind：提醒句含 HANDOFF 路徑與本窗 session；找不到＝零輸出
setup
out="$(remind)"
check "remind：提到 HANDOFF 路徑" has "${out}" "${H}"
check "remind：要求核對本窗 session" has "${out}" 'session= 是否為本窗的 abcdef12'
: > "${AGENT_RELAY_LOCAL_FILE}"
out="$(remind)"
check "remind：找不到 HANDOFF 時零輸出" [ -z "${out}" ]

# ── 需求卡 hook：slash command 不印需求卡（含第一行之後接很長的內容，舊版 pipe 寫法會誤判）
card() {
  jq -nc --arg p "$1" '{hook_event_name:"UserPromptSubmit",prompt:$p}' | "${HOOK_BASH}" "${HOOKS}/task-card-session.sh" 2>/dev/null
}
long="$(head -c 300000 /dev/zero | tr '\0' 'x')"
misfire=0
for _ in 1 2 3 4 5; do
  has "$(card $'/ko 參數\n'"${long}")" '需求卡' && misfire=$((misfire + 1))
done
check "需求卡：/ko 後接長內容 5 次都不誤印（實際誤印 ${misfire} 次）" [ "${misfire}" -eq 0 ]
check "需求卡：/ko 不印" lacks "$(card '/ko')" '需求卡'
check "需求卡：開始派工 不印" lacks "$(card '開始派工')" '需求卡'
check "需求卡：一般任務會印" has "$(card '幫我改一個檔')" '需求卡'
check "需求卡：絕對路徑開頭不算 slash command" has "$(card '/Users/x 看一下')" '需求卡'

# ── 缺工具警告（task-card-session.sh 開場）：PATH 裡拿掉 jq 或 perl，開場要印一行警告；一般訊息不印；工具都在時開場輸出不含警告
# nopath <要拿掉的工具…>：建一個 PATH 目錄，連到 /usr/bin、/bin 的所有指令，只缺指定的工具
nopath() {
  local d f
  d="${T}/path-no-$(printf '%s' "$*" | tr ' ' '-')"
  mkdir -p "${d}"
  for f in /usr/bin/* /bin/*; do
    case " $* " in *" $(basename "${f}") "*) continue ;; esac
    [ -e "${d}/$(basename "${f}")" ] || ln -s "${f}" "${d}/$(basename "${f}")"
  done
  printf '%s' "${d}"
}
start_json='{"hook_event_name":"SessionStart","source":"startup"}'
p_nojq="$(nopath jq)"
out="$(printf '%s' "${start_json}" | PATH="${p_nojq}" "${HOOK_BASH}" "${HOOKS}/task-card-session.sh" 2>/dev/null)"
check "缺工具：沒有 jq 時開場印警告" has "${out}" '找不到 jq'
check "缺工具：沒有 jq 時警告只有一行" [ "$(printf '%s\n' "${out}" | grep -c '⚠️')" -eq 1 ]
out="$(printf '%s' '{"hook_event_name":"SessionStart","source":"compact"}' | PATH="${p_nojq}" "${HOOK_BASH}" "${HOOKS}/task-card-session.sh" 2>/dev/null)"
check "缺工具：compact 開場不印警告" [ -z "${out}" ]
out="$(printf '%s' '{"hook_event_name":"UserPromptSubmit","prompt":"幫我改檔"}' | PATH="${p_nojq}" "${HOOK_BASH}" "${HOOKS}/task-card-session.sh" 2>/dev/null)"
check "缺工具：一般訊息不印警告" lacks "${out}" '找不到'
out="$(printf '%s' "${start_json}" | PATH="${p_nojq}" "${HOOK_BASH}" "${HOOKS}/bash-guard.sh" 2>/dev/null; echo "exit=$?")"
check "缺工具：沒有 jq 時 bash-guard 仍放行（exit 0、不擋所有指令）" has "${out}" 'exit=0'
p_noperl="$(nopath perl)"
out="$(printf '%s' "${start_json}" | PATH="${p_noperl}" "${HOOK_BASH}" "${HOOKS}/task-card-session.sh" 2>/dev/null)"
check "缺工具：沒有 perl 時開場印警告" has "${out}" '找不到 perl'
check "缺工具：沒有 perl 但有 jq 時，需求卡全文照常注入" has "${out}" '新任務先交需求卡'
out="$(printf '%s' "${start_json}" | "${HOOK_BASH}" "${HOOKS}/task-card-session.sh" 2>/dev/null)"
check "缺工具：工具都在時開場不印警告" lacks "${out}" '⚠️ hooks 部分失效'
check "缺工具：工具都在時開場照常注入需求卡全文" has "${out}" '新任務先交需求卡'

# ── 子代理硬規則 hook（subagent-start.sh）：輸出合法 JSON、注入語言與規則行；語言讀不到時改注入後備語言行
sub_ctx() {  # 用假 HOME 跑 hook，印 additionalContext；JSON 不合法時印 INVALID-JSON
  local raw
  raw="$(printf '%s' '{"hook_event_name":"SubagentStart","agent_type":"Explore"}' | HOME="${C}/home" "${HOOK_BASH}" "${HOOKS}/subagent-start.sh" 2>/dev/null)"
  jq -er 'select(.hookSpecificOutput.hookEventName == "SubagentStart") | .hookSpecificOutput.additionalContext' <<< "${raw}" 2>/dev/null || echo INVALID-JSON
}
setup
printf 'setup:language=zh-TW\n' > "${C}/home/.claude/personal/_global.md"
out="$(sub_ctx)"
check "子代理規則：輸出是合法 JSON" lacks "${out}" 'INVALID-JSON'
check "子代理規則：zh-TW 注入正體中文語言行" has "${out}" '全程使用正體中文（台灣）回覆'
check "子代理規則：注入不 git add／commit" has "${out}" '不要自己 `git add`'
check "子代理規則：注入 檔案:行號" has "${out}" '`檔案:行號`'
check "子代理規則：注入偏離舉手" has "${out}" '偏離：原做法'
check "子代理規則：注入筆記候選四類" has "${out}" '定案、踩坑、狀態變更、新待辦'
check "子代理規則：不注入規則檔的說明段" lacks "${out}" '這份檔案是什麼'
printf 'setup:language=TODO\n' > "${C}/home/.claude/personal/_global.md"
out="$(sub_ctx)"
check "子代理規則：語言是 TODO 時注入後備語言行" has "${out}" '照指揮官（主對話）使用的語言回報'
check "子代理規則：語言是 TODO 時規則照常注入" has "${out}" '筆記候選'
rm -f "${C}/home/.claude/personal/_global.md"
out="$(sub_ctx)"
check "子代理規則：沒有個人層時注入後備語言行" has "${out}" '照指揮官（主對話）使用的語言回報'
check "子代理規則：沒有個人層時仍是合法 JSON" lacks "${out}" 'INVALID-JSON'
ln -s "${C}/nowhere.md" "${C}/home/.claude/personal/_global.md"
out="$(sub_ctx)"
check "子代理規則：個人層是死連結時注入後備語言行" has "${out}" '照指揮官（主對話）使用的語言回報'
printf 'setup:language=ja\n' > "${C}/home/.claude/personal/_global.md.real"
rm -f "${C}/home/.claude/personal/_global.md"
mv "${C}/home/.claude/personal/_global.md.real" "${C}/home/.claude/personal/_global.md"
out="$(sub_ctx)"
check "子代理規則：其他語言代碼注入英文指示" has "${out}" 'Always reply in ja'
# 規則檔不見：複製 hook 到沒有規則檔的資料夾跑，要注入警告、仍是合法 JSON
mkdir -p "${C}/lonely"
cp "${HOOKS}/subagent-start.sh" "${C}/lonely/"
raw="$(printf '%s' '{}' | HOME="${C}/home" "${HOOK_BASH}" "${C}/lonely/subagent-start.sh" 2>/dev/null)"
out="$(jq -er '.hookSpecificOutput.additionalContext' <<< "${raw}" 2>/dev/null || echo INVALID-JSON)"
check "子代理規則：規則檔不見時注入警告" has "${out}" '規則檔'
check "子代理規則：規則檔不見時仍是合法 JSON" lacks "${out}" 'INVALID-JSON'

# ── 開場機密掃描：MCP 設定檔（~/.claude.json、專案 .mcp.json）也要掃，且不印出命中內容
setup
# 假 token 在執行時組出來，避免這支測試檔本身被機密掃描工具當成真 token
fake="gh""p_$(head -c 36 /dev/zero | tr '\0' 'a')"
printf '{"mcpServers":{"x":{"headers":{"Authorization":"token %s"}}}}\n' "${fake}" > "${C}/home/.claude.json"
printf '{"mcpServers":{"y":{"env":{"T":"%s"}}}}\n' "${fake}" > "${C}/proj/.mcp.json"
out="$(jq -nc --arg c "${C}/proj" '{source:"startup",cwd:$c}' | HOME="${C}/home" "${HOOK_BASH}" "${HOOKS}/secret-scan-session.sh")"
check "機密掃描：掃到 ~/.claude.json" has "${out}" '.claude.json'
check "機密掃描：掃到專案 .mcp.json" has "${out}" '.mcp.json'
check "機密掃描：不印出 token 內容" lacks "${out}" "${fake}"
rm -f "${C}/home/.claude.json" "${C}/proj/.mcp.json"
out="$(jq -nc --arg c "${C}/proj" '{source:"startup",cwd:$c}' | HOME="${C}/home" "${HOOK_BASH}" "${HOOKS}/secret-scan-session.sh")"
check "機密掃描：乾淨時零輸出" [ -z "${out}" ]

# ── 跨 repo 改檔詢問（cross-repo-edit.sh）：目標在別的 git repo 才回 ask；同 repo、worktree、非 git 路徑、筆記目錄都零輸出；
#    PostToolUse 記下已獲准的 repo，同 session 同 repo 之後零輸出
xrepo() {  # $1＝cwd、$2＝目標路徑、$3＝工具名（預設 Edit）、$4＝事件（預設 PreToolUse）、$5＝session_id（預設 sess-1）；印 hook 原始輸出
  jq -nc --arg c "$1" --arg f "$2" --arg t "${3:-Edit}" --arg e "${4:-PreToolUse}" --arg s "${5-sess-1}" \
    '{hook_event_name:$e,session_id:$s,tool_name:$t,cwd:$c,tool_input:{file_path:$f}}' \
    | HOME="${C}/home" "${HOOK_BASH}" "${HOOKS}/cross-repo-edit.sh"
}
decision() { printf '%s' "$1" | jq -r '.hookSpecificOutput.permissionDecision // "none"' 2>/dev/null || echo INVALID-JSON; }
XSTATE="${C}/home/.claude/state/cross-repo-approved"
setup
git -C "${C}/proj" -c user.email=t@example.invalid -c user.name=t commit -qm init --allow-empty
mkdir -p "${C}/other" "${C}/plain"
git -C "${C}/other" init -q
git -C "${C}/proj" worktree add -q "${C}/wt" 2>/dev/null
ln -s "${C}/other/x.md" "${C}/proj/link-to-other.md"
out="$(xrepo "${C}/proj" "${C}/proj/a.md")"
check "跨 repo 詢問：同 repo 零輸出" [ -z "${out}" ]
out="$(xrepo "${C}/proj" "${C}/proj/new/deep/b.md" Write)"
check "跨 repo 詢問：同 repo 裡還不存在的資料夾零輸出" [ -z "${out}" ]
out="$(xrepo "${C}/wt" "${C}/proj/a.md")"
check "跨 repo 詢問：worktree 改主 checkout 零輸出" [ -z "${out}" ]
out="$(xrepo "${C}/proj" "${C}/plain/c.md")"
check "跨 repo 詢問：不在 git repo 的路徑零輸出" [ -z "${out}" ]
out="$(xrepo "${C}/plain" "${C}/plain/c.md")"
check "跨 repo 詢問：cwd 與目標都不在 git repo 零輸出" [ -z "${out}" ]
git -C "${C}/notes" init -q
out="$(xrepo "${C}/proj" "${H}")"
check "跨 repo 詢問：筆記目錄（本身是 git repo）零輸出" [ -z "${out}" ]
out="$(xrepo "${C}/proj" "${C}/other/x.md")"
check "跨 repo 詢問：別的 repo 回 ask" [ "$(decision "${out}")" = "ask" ]
r="$(printf '%s' "${out}" | jq -r '.hookSpecificOutput.permissionDecisionReason // ""' 2>/dev/null)"
check "跨 repo 詢問：理由寫出對方 repo 路徑" has "${r}" "${C}/other"
check "跨 repo 詢問：理由說明核准的效果" has "${r}" '之後改這個 repo 不再問'
r="$(printf '%s' "${out}" | jq -r '.hookSpecificOutput.additionalContext // ""' 2>/dev/null)"
check "跨 repo 詢問：給模型的提醒指到 DELEGATION_TEMPLATES §6-1" has "${r}" 'DELEGATION_TEMPLATES.md §6-1'
out="$(xrepo "${C}/proj" "${C}/proj/link-to-other.md")"
check "跨 repo 詢問：symlink 指到別的 repo 也詢問" [ "$(decision "${out}")" = "ask" ]
out="$(xrepo "${C}/plain" "${C}/other/x.md")"
check "跨 repo 詢問：cwd 不在 git repo、目標在 repo 也詢問" [ "$(decision "${out}")" = "ask" ]
check "跨 repo 詢問：cwd 不在 git repo 時理由寫明" has "${out}" '不在任何 git repo'
check "跨 repo 詢問：詢問本身不寫狀態檔" [ ! -e "${XSTATE}/sess-1" ]
# PostToolUse（改檔成功）→ 記下；同 session 同 repo 不再問，別的 session 仍問
out="$(xrepo "${C}/proj" "${C}/proj/a.md" Edit PostToolUse)"
check "跨 repo 詢問：同 repo 改檔成功不寫狀態檔" [ ! -e "${XSTATE}/sess-1" ]
out="$(xrepo "${C}/proj" "${C}/other/x.md" Edit PostToolUse)"
check "跨 repo 詢問：PostToolUse 零輸出" [ -z "${out}" ]
check "跨 repo 詢問：核准後記進狀態檔" grep -qxF "$(git -C "${C}/other" rev-parse --path-format=absolute --git-common-dir)" "${XSTATE}/sess-1"
out="$(xrepo "${C}/proj" "${C}/other/y.md" Write)"
check "跨 repo 詢問：同 session 同 repo 之後零輸出" [ -z "${out}" ]
out="$(xrepo "${C}/plain" "${C}/other/x.md")"
check "跨 repo 詢問：同 session 換 cwd 改同 repo 也零輸出" [ -z "${out}" ]
xrepo "${C}/proj" "${C}/other/z.md" Edit PostToolUse >/dev/null
check "跨 repo 詢問：重複核准不重複記" [ "$(wc -l < "${XSTATE}/sess-1" | tr -d ' ')" = "1" ]
out="$(xrepo "${C}/proj" "${C}/other/x.md" Edit PreToolUse sess-2)"
check "跨 repo 詢問：別的 session 仍詢問" [ "$(decision "${out}")" = "ask" ]
mkdir -p "${C}/third"; git -C "${C}/third" init -q
out="$(xrepo "${C}/proj" "${C}/third/t.md")"
check "跨 repo 詢問：同 session 別的 repo 仍詢問" [ "$(decision "${out}")" = "ask" ]
# session_id 缺或有怪字元
out="$(xrepo "${C}/proj" "${C}/third/t.md" Edit PreToolUse "")"
check "跨 repo 詢問：沒有 session_id 照樣詢問" [ "$(decision "${out}")" = "ask" ]
xrepo "${C}/proj" "${C}/third/t.md" Edit PostToolUse "" >/dev/null
check "跨 repo 詢問：沒有 session_id 不寫狀態檔" [ "$(find "${XSTATE}" -type f | wc -l | tr -d ' ')" = "1" ]
xrepo "${C}/proj" "${C}/third/t.md" Edit PostToolUse "../../evil" >/dev/null
check "跨 repo 詢問：session_id 有路徑字元不會寫到狀態目錄外" [ ! -e "${C}/home/.claude/evil" ]
check "跨 repo 詢問：session_id 濾掉路徑字元後才當檔名" [ -f "${XSTATE}/evil" ]
# 超過 7 天的狀態檔在下次記錄時清掉
touch -t 202001010000 "${XSTATE}/evil"
xrepo "${C}/proj" "${C}/other/x.md" Edit PostToolUse sess-3 >/dev/null
check "跨 repo 詢問：超過 7 天的狀態檔被清掉" [ ! -e "${XSTATE}/evil" ]
out="$(printf '' | HOME="${C}/home" "${HOOK_BASH}" "${HOOKS}/cross-repo-edit.sh"; echo "exit=$?")"
check "跨 repo 詢問：stdin 空＝放行（exit 0、零輸出）" [ "${out}" = "exit=0" ]

# ── 本機設定檔讀寫入口（tools/machine-paths.sh）
MP=(env AGENT_RELAY_TEST_MODE=1 AGENT_RELAY_LOCAL_FILE="${T}/mp/agent-relay-kit.local" HOME="${T}/mp-home" "${HOOK_BASH}" "${ROOT}/tools/machine-paths.sh")
rm -rf "${T}/mp" "${T}/mp-home"; mkdir -p "${T}/mp" "${T}/mp-home"
check "本機檔：path 印測試指定的路徑" [ "$("${MP[@]}" path)" = "${T}/mp/agent-relay-kit.local" ]
"${MP[@]}" get notes_dir.a >/dev/null 2>&1; code=$?
check "本機檔：檔案不存在時 get＝exit 1" [ "${code}" -eq 1 ]
out="$("${MP[@]}" set notes_dir.a /abs/a)"
check "本機檔：set 回報已寫入" has "${out}" '已寫入'
check "本機檔：第一次 set 從模板建檔（留著說明）" grep -q '允許的鍵' "${T}/mp/agent-relay-kit.local"
check "本機檔：get 讀回 set 的值" [ "$("${MP[@]}" get notes_dir.a)" = "/abs/a" ]
"${MP[@]}" set notes_dir.a /abs/a2 >/dev/null
check "本機檔：同鍵再 set 是換掉、不重複" [ "$(grep -c '^notes_dir\.a=' "${T}/mp/agent-relay-kit.local")" = 1 ]
check "本機檔：換掉後讀到新值" [ "$("${MP[@]}" get notes_dir.a)" = "/abs/a2" ]
# shellcheck disable=SC2088  # 刻意寫字面上的 ~/，測腳本的展開
"${MP[@]}" set notes_dir.b '~/n/b' >/dev/null
check "本機檔：~/ 開頭展開成 HOME" [ "$("${MP[@]}" get notes_dir.b)" = "${T}/mp-home/n/b" ]
"${MP[@]}" set notes_dir.c relative/path >/dev/null 2>&1; code=$?
check "本機檔：值不是絕對路徑也不是 ~/＝exit 2" [ "${code}" -eq 2 ]
"${MP[@]}" set gh_config_dir /x >/dev/null 2>&1; code=$?
check "本機檔：鍵不在允許清單＝set exit 2" [ "${code}" -eq 2 ]
printf 'gh_config_dir=/x\nnotes_dir.d=/first\nnotes_dir.d=/second\n' >> "${T}/mp/agent-relay-kit.local"
"${MP[@]}" get gh_config_dir >/dev/null 2>&1; code=$?
check "本機檔：鍵不在允許清單＝get exit 2（手寫進去的也不讀）" [ "${code}" -eq 2 ]
check "本機檔：list 不列允許清單外的鍵" lacks "$("${MP[@]}" list)" 'gh_config_dir'
check "本機檔：同鍵手寫兩次取第一筆" [ "$("${MP[@]}" get notes_dir.d)" = "/first" ]
"${MP[@]}" get 'notes_dir.a/../x' >/dev/null 2>&1; code=$?
check "本機檔：專案名含路徑字元＝exit 2" [ "${code}" -eq 2 ]
for k in personal_dir repo_dir.x notes_dir.x; do
  "${MP[@]}" set "${k}" /ok >/dev/null 2>&1; code=$?
  check "本機檔：模板列的鍵 ${k} 可寫" [ "${code}" -eq 0 ]
done
check "本機檔：模板列的三類鍵與腳本一致" [ "$(grep -Eo '^#   (notes_dir\.<專案名>|repo_dir\.<專案名>|personal_dir)' "${ROOT}/templates/agent-relay-kit.local.template" | wc -l | tr -d ' ')" = 3 ]
out="$(env -u AGENT_RELAY_TEST_MODE -u AGENT_RELAY_LOCAL_FILE "${HOOK_BASH}" "${ROOT}/tools/machine-paths.sh" path)"
check "本機檔：預設位置＝工具包的上一層" [ "${out}" = "$(cd -P "${ROOT}/.." && pwd)/agent-relay-kit.local" ]
out="$(env -u AGENT_RELAY_TEST_MODE AGENT_RELAY_LOCAL_FILE=/should/not/use "${HOOK_BASH}" "${ROOT}/tools/machine-paths.sh" path)"
check "本機檔：只設 AGENT_RELAY_LOCAL_FILE 不生效（仍是預設位置）" [ "${out}" = "$(cd -P "${ROOT}/.." && pwd)/agent-relay-kit.local" ]

if [ "${fail}" -eq 0 ]; then
  echo "✅ hooks：${total} 項斷言全部符合"
  exit 0
fi
echo "❌ hooks：${total} 項斷言中 ${fail} 項不符"
exit 1
