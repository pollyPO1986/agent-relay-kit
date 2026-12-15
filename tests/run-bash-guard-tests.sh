#!/bin/bash
# run-bash-guard-tests.sh — 用 tests/bash-guard-cases.tsv 跑 hooks/bash-guard.sh 回歸測試。
# 用法：bash tests/run-bash-guard-tests.sh（在 repo 根目錄或任何位置皆可）。全部符合＝exit 0；有不符＝列出並 exit 1。
# 依賴 jq（bash-guard.sh 本身也要）。CI：.github/workflows/shell-checks.yml。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GUARD="${ROOT}/hooks/bash-guard.sh"
CASES="${ROOT}/tests/bash-guard-cases.tsv"

command -v jq >/dev/null 2>&1 || { echo "❌ 需要 jq" >&2; exit 1; }

total=0
fail=0
while IFS= read -r line || [ -n "${line}" ]; do
  case "${line}" in ''|'#'*) continue ;; esac
  expect="${line%%	*}"
  cmd="${line#*	}"
  cmd="${cmd//⏎/$'\n'}"   # tsv 一行一案；⏎ 代表換行（多行指令，例如 heredoc）
  total=$((total + 1))
  jq -nc --arg c "${cmd}" '{tool_input:{command:$c}}' | bash "${GUARD}" >/dev/null 2>&1
  code=$?
  case "${code}" in 2) got="擋" ;; 0) got="放" ;; *) got="exit ${code}" ;; esac
  if [ "${got}" != "${expect}" ]; then
    fail=$((fail + 1))
    printf '❌ 預期 %s、實際 %s：%s\n' "${expect}" "${got}" "${cmd}"
  fi
done < "${CASES}"

if [ "${fail}" -eq 0 ]; then
  echo "✅ bash-guard：${total} 案全部符合"
  exit 0
fi
echo "❌ bash-guard：${total} 案中 ${fail} 案不符"
exit 1
