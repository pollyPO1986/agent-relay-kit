#!/bin/bash
# cross-repo-edit.sh — 跨 repo 改檔提醒 hook（全域，掛 ~/.claude/settings.json 的 PreToolUse，matcher Edit|Write|NotebookEdit）。
#
# 用途：Edit／Write／NotebookEdit 的目標檔屬於「另一個 git repo」時，用 hookSpecificOutput.additionalContext
#   注入一句事實句，指到 rules/DELEGATION_TEMPLATES.md §6-1（跨 repo 改檔先看那個 repo 有沒有窗、使用者選了代做才改）。
#   只提醒、不擋：不回 permissionDecision，工具照一般權限流程走（hooks/README.md §10）。
# 「另一個 git repo」的判法：目標檔（是 symlink 先解開）最近一層存在的資料夾，跟 cwd，各自的 git common dir 不同。
#   用 common dir 比，同一個 repo 的 worktree 與主 checkout 算同一個 repo。
# 不提醒：目標不在任何 git repo（暫存區、~/.claude 底下的 memory、不進版控的筆記目錄）；cwd 不在 git repo；
#   目標在本專案的筆記目錄（個人層 setup:notes_dir，用同目錄 handoff-locate.sh 定位；筆記目錄自己是 git repo 也不提醒）。
# 故障放行：jq 不在、stdin 空、欄位缺、git 失敗＝exit 0 無輸出，不影響改檔。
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
cwd_common="$(common_of "${cwd}")" || exit 0
[ -n "${cwd_common}" ] || exit 0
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

top="$(git -C "${dir_real}" rev-parse --show-toplevel 2>/dev/null)" || top="${dir_real}"
msg="這次 ${tool} 的目標 ${target} 屬於另一個 git repo（${top}），不是目前工作目錄所在的 repo。跨 repo 改檔的做法在 ~/.claude/agent-relay-rules/DELEGATION_TEMPLATES.md §6-1：那個 repo 有窗開著就派給它，沒有就問使用者開新窗還是由本窗代做；使用者已經選了由本窗代做的話，照常改。"
jq -nc --arg m "${msg}" '{hookSpecificOutput: {hookEventName: "PreToolUse", additionalContext: $m}}'
exit 0
