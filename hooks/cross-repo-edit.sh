#!/bin/bash
# cross-repo-edit.sh — 跨 repo 改檔詢問 hook（全域，掛 ~/.claude/settings.json 的 PreToolUse 與 PostToolUse，matcher 都是 Edit|Write|NotebookEdit）。
#
# 用途：Edit／Write／NotebookEdit 的目標檔屬於「另一個 git repo」時，改之前先跳詢問給使用者（hooks/README.md §10）：
#   PreToolUse：這個 session 還沒獲准改那個 repo → 回 permissionDecision "ask"（理由給使用者看）＋ additionalContext（指到
#     rules/DELEGATION_TEMPLATES.md §6-1，給模型）。已獲准 → 無輸出，照一般權限流程走。
#   PostToolUse（只在改檔成功後觸發）：同樣判定是跨 repo 時，把那個 repo 記進這個 session 的狀態檔，之後同 session 改同 repo 不再問。
#     使用者拒絕＝工具沒執行＝PostToolUse 不觸發＝不記。
# 「另一個 git repo」的判法：目標檔（是 symlink 先解開）最近一層存在的資料夾，跟 cwd，各自的 git common dir 不同。
#   用 common dir 比，同一個 repo 的 worktree 與主 checkout 算同一個 repo。cwd 不在任何 git repo 時，目標只要在 git repo 就算「另一個」。
# 不詢問：目標不在任何 git repo（暫存區、~/.claude 底下的 memory、不進版控的筆記目錄）；
#   目標在本專案的筆記目錄（個人層 setup:notes_dir，用同目錄 handoff-locate.sh 定位；筆記目錄自己是 git repo 也不詢問）。
# 狀態檔：${HOME}/.claude/state/cross-repo-approved/<session_id>，一行一個已獲准 repo 的 git common dir；超過 7 天的檔在記錄時順手清掉。
#   子代理改檔帶的是主對話的 session_id（實測），所以子代理獲准也算同一個窗。
# 故障放行：jq 不在、stdin 空、欄位缺、git 失敗＝exit 0 無輸出，不影響改檔。session_id 缺＝照樣詢問，只是不記。
#   語法錯誤會在執行前就 exit 2（PreToolUse 的 exit 2＝擋下這次改檔），改這支要跑 tests/run-hook-tests.sh（rules/KNOWN_ISSUES.md §4）。
# bash 3.2 相容；依賴 jq、git。

set -uo pipefail
trap 'exit 0' ERR

command -v jq >/dev/null 2>&1 || exit 0
command -v git >/dev/null 2>&1 || exit 0
input="$(cat)"
[ -n "${input}" ] || exit 0
target="$(printf '%s' "${input}" | jq -r '.tool_input.file_path // .tool_input.notebook_path // ""' 2>/dev/null)" || exit 0
cwd="$(printf '%s' "${input}" | jq -r '.cwd // ""' 2>/dev/null)" || exit 0
tool="$(printf '%s' "${input}" | jq -r '.tool_name // "改檔"' 2>/dev/null)" || tool="改檔"
event="$(printf '%s' "${input}" | jq -r '.hook_event_name // "PreToolUse"' 2>/dev/null)" || event="PreToolUse"
sid="$(printf '%s' "${input}" | jq -r '.session_id // ""' 2>/dev/null)" || sid=""
# session_id 當檔名用：只留英數、底線、連字號，防路徑穿越
sid="$(printf '%s' "${sid}" | tr -cd 'A-Za-z0-9_-')"
[ -n "${target}" ] && [ -n "${cwd}" ] && [ -d "${cwd}" ] || exit 0
case "${target}" in /*) ;; *) target="${cwd}/${target}" ;; esac

# 目標是 symlink：改看連結目標（相對連結以連結所在資料夾為準）
if [ -L "${target}" ]; then
  link="$(readlink "${target}")" || exit 0
  case "${link}" in /*) target="${link}" ;; *) target="$(dirname "${target}")/${link}" ;; esac
fi

# 最近一層存在的資料夾（新建檔時目標資料夾可能還不存在）
dir="$(dirname "${target}")"
while [ ! -d "${dir}" ] && [ "${dir}" != "/" ]; do dir="$(dirname "${dir}")"; done
dir_real="$(cd -P "${dir}" 2>/dev/null && pwd)" || exit 0

common_of() { git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null; }
target_common="$(common_of "${dir_real}")" || exit 0
[ -n "${target_common}" ] || exit 0
cwd_common="$(common_of "${cwd}")" || cwd_common=""
[ "${target_common}" = "${cwd_common}" ] && exit 0

# 本專案的筆記目錄不算別的 repo
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "${HERE}/handoff-locate.sh" ]; then
  # shellcheck source=handoff-locate.sh
  . "${HERE}/handoff-locate.sh"
  HANDOFF=""
  if locate_handoff "${cwd}" 2>/dev/null; then
    notes_real="$(cd -P "$(dirname "${HANDOFF}")" 2>/dev/null && pwd)" || notes_real=""
    if [ -n "${notes_real}" ]; then
      case "${dir_real}/" in "${notes_real}/"*) exit 0 ;; esac
    fi
  fi
fi

state_dir="${HOME}/.claude/state/cross-repo-approved"
state_file=""
[ -n "${sid}" ] && state_file="${state_dir}/${sid}"

# PostToolUse：改檔成功＝使用者核准過（或先前已獲准），記下來
if [ "${event}" = "PostToolUse" ]; then
  [ -n "${state_file}" ] || exit 0
  mkdir -p "${state_dir}" 2>/dev/null || exit 0
  grep -qxF -- "${target_common}" "${state_file}" 2>/dev/null || printf '%s\n' "${target_common}" >> "${state_file}"
  find "${state_dir}" -type f -mtime +7 -delete 2>/dev/null
  exit 0
fi
[ "${event}" = "PreToolUse" ] || exit 0

# 這個 session 已獲准改這個 repo：不再問
if [ -n "${state_file}" ] && grep -qxF -- "${target_common}" "${state_file}" 2>/dev/null; then
  exit 0
fi

top="$(git -C "${dir_real}" rev-parse --show-toplevel 2>/dev/null)" || top="${dir_real}"
if [ -n "${cwd_common}" ]; then
  here="$(git -C "${cwd}" rev-parse --show-toplevel 2>/dev/null)" || here="${cwd}"
  here_desc="本窗工作目錄所在的 repo（${here}）"
else
  here_desc="本窗工作目錄 ${cwd}（不在任何 git repo）"
fi
reason="跨 repo 改檔：${tool} 的目標 ${target} 屬於另一個 git repo（${top}），不是${here_desc}。核准＝由本窗代做，這個窗之後改這個 repo 不再問；拒絕＝不改，改派給那個 repo 的窗。"
ctx="跨 repo 改檔的做法在 ~/.claude/agent-relay-rules/DELEGATION_TEMPLATES.md §6-1：那個 repo 有窗開著就派給它，沒有就問使用者開新窗還是由本窗代做。使用者在詢問視窗拒絕了這次改檔的話，不要換別的工具重試，先問使用者要派給哪個窗。"
jq -nc --arg r "${reason}" --arg c "${ctx}" \
  '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $r, additionalContext: $c}}'
exit 0
