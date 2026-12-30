#!/bin/bash
# handoff-locate.sh — 被 handoff-autosnapshot.sh／handoff-remind.sh `source` 的共用定位邏輯（不直接執行）。
#
# 用途：從 hook stdin JSON 的 cwd 出發，三跳定位該專案筆記目錄的 HANDOFF.md。
# 三跳判準（任一跳失敗＝呼叫端靜默 exit 0；本檔絕不報錯、絕不建檔）：
#   1. 專案 root：`git worktree list` 第一列＝主 checkout（在 worktree 內也回到主 repo）；
#      失敗退 `git rev-parse --show-toplevel`；再失敗＝找不到。
#   2. 專案名：grep 專案 root `CLAUDE.md` 的 `@~/.claude/personal/<專案名>.md`（排除 `_global`）。
#   3. 筆記目錄：本機設定檔 agent-relay-kit.local 的 `notes_dir.<專案名>`（經 ../tools/machine-paths.sh 讀，
#      位置與格式見 templates/agent-relay-kit.local.template）；沒有這個鍵或目錄不存在＝找不到。
#      HANDOFF=<notes_dir>/HANDOFF.md，檔案不存在＝找不到。
#      測試要換本機設定檔：AGENT_RELAY_TEST_MODE=1＋AGENT_RELAY_LOCAL_FILE=<路徑>（machine-paths.sh 認）。
# 為何靜默：hook 在每次壓縮／重啟都會跑，沒接筆記模組的專案（沒個人層、本機設定檔沒有這個專案）是常態，
#   不是錯誤；stderr 輸出會干擾使用者畫面，所以只用 return code 表達「找不到」。
# 測試用環境變數：HANDOFF_TEST_MODE=1 且 HANDOFF_OVERRIDE=<路徑> ＝三跳照跑，但最後把 HANDOFF 換成該路徑
#   （避免對真檔寫入）。兩個都要設才生效——只設 HANDOFF_OVERRIDE（例：殘留在 shell 環境）會被忽略。
#
# 介面：`locate_handoff "<cwd>"` → 成功 return 0 並設定全域變數 HANDOFF（絕對路徑）；失敗 return 1。
# bash 3.2 相容：變數一律 ${VAR}，不用 mapfile／關聯陣列。

locate_handoff() {
  local cwd="${1}"
  local root=""
  local project=""
  local tools=""
  local notes_dir=""
  local candidate=""

  [ -n "${cwd}" ] && [ -d "${cwd}" ] || return 1

  # 跳 1：專案 root（主 checkout）；用 --porcelain，路徑含空白也完整
  root="$(git -C "${cwd}" worktree list --porcelain 2>/dev/null | sed -n '1s/^worktree //p')" || root=""
  if [ -z "${root}" ] || [ ! -d "${root}" ]; then
    root="$(git -C "${cwd}" rev-parse --show-toplevel 2>/dev/null)" || root=""
  fi
  [ -n "${root}" ] && [ -d "${root}" ] || return 1
  [ -f "${root}/CLAUDE.md" ] || return 1

  # 跳 2：專案名（排除全域層 _global）
  project="$(grep -o '@~/\.claude/personal/[^/[:space:]]*\.md' "${root}/CLAUDE.md" 2>/dev/null \
    | grep -v '/_global\.md$' | head -1 | sed -e 's#^@~/\.claude/personal/##' -e 's#\.md$##')" || project=""
  [ -n "${project}" ] || return 1

  # 跳 3：筆記目錄＝本機設定檔的 notes_dir.<專案名>（讀法只住 tools/machine-paths.sh；它負責 ~/ 展開與鍵的檢查）
  tools="$(cd -P "$(dirname "${BASH_SOURCE[0]}")/../tools" 2>/dev/null && pwd)" || return 1
  [ -f "${tools}/machine-paths.sh" ] || return 1
  notes_dir="$(bash "${tools}/machine-paths.sh" get "notes_dir.${project}" 2>/dev/null)" || return 1
  [ -n "${notes_dir}" ] && [ -d "${notes_dir}" ] || return 1

  candidate="${notes_dir}/HANDOFF.md"
  if [ "${HANDOFF_TEST_MODE:-}" = "1" ] && [ -n "${HANDOFF_OVERRIDE:-}" ]; then
    candidate="${HANDOFF_OVERRIDE}"
  fi
  [ -f "${candidate}" ] || return 1

  # HANDOFF 是給呼叫端（source 本檔的腳本）讀的全域變數
  # shellcheck disable=SC2034
  HANDOFF="${candidate}"
  return 0
}
