#!/bin/bash
# secret-scan-session.sh — Claude Code 開場機密掃描 hook（全域，掛 ~/.claude/settings.json SessionStart）。
#
# 用途：「Yes, and don't ask again」會把允許規則寫進 settings 檔；指令裡若帶 token／密碼就跟著明文落檔
#   （行為與處置的權威＝rules/KNOWN_ISSUES.md §1）。本腳本在開場掃「這個 session 可能寫到的」settings 檔，
#   命中才印警告（plain-text stdout 會注入模型 context，由模型轉告使用者）；乾淨＝零輸出、不吃 token。
# 掃描範圍：~/.claude/settings.json＋專案的 .claude/settings.json、.claude/settings.local.json，
#   以及 MCP 設定：~/.claude.json（local／user 範圍）、專案根目錄 .mcp.json（project 範圍）。
#   專案 root 取主 checkout（官方：rule 存在 git repo root、經 worktree 解析回主 checkout）；
#   不在 git repo＝改掃 cwd 下同名檔。全家目錄掃描成本高（~3 秒），不放 hook，改用 `--all` 手動跑。
# 只報「檔案:行號＋類型」，**絕不印出命中內容**——警告本身不能把機密再帶進 context／transcript。
# 不含 compact：同一 session 的壓縮不會新增落檔來源，開場掃過即可（hooks/README.md §7）。
# 執行期錯誤＝靜默 exit 0（不能因 hook 壞掉卡住開 session）。
#   語法錯誤除外：bash 在執行前就以 exit 2 結束，trap 攔不到；SessionStart 不擋，但掃描失效（rules/KNOWN_ISSUES.md §4）。
# bash 3.2 相容；依賴 jq、git（git 缺席時退回 cwd）。

set -euo pipefail
trap 'exit 0' ERR

# 手動全掃模式（/audit-workflow 與 KNOWN_ISSUES §1 用）：`hooks/secret-scan-session.sh --all`
#   掃家目錄 5 層內全部 .claude/settings*.json，不讀 stdin、不需 jq；跟 hook 共用下方同一份正則。
mode="hook"
[ "${1:-}" = "--all" ] && mode="all"

if [ "${mode}" = "hook" ]; then
  command -v jq >/dev/null 2>&1 || exit 0

  input="$(cat)"
  [ -n "${input}" ] || exit 0

  source_type="$(printf '%s' "${input}" | jq -r '.source // ""' 2>/dev/null)" || exit 0
  case "${source_type}" in
    startup|resume|clear) ;;
    *) exit 0 ;;
  esac

  cwd="$(printf '%s' "${input}" | jq -r '.cwd // ""' 2>/dev/null)" || exit 0
  [ -n "${cwd}" ] && [ -d "${cwd}" ] || cwd="${PWD}"

  project_root="${cwd}"
  if command -v git >/dev/null 2>&1; then
    common_dir="$(git -C "${cwd}" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || common_dir=""
    if [ -n "${common_dir}" ]; then
      project_root="$(dirname "${common_dir}")"
    fi
  fi
  # MCP 伺服器設定也會落明文 token（`claude mcp add --header "Authorization: Bearer …"`、`--env KEY=…`）：
  # local／user 範圍存 ~/.claude.json，project 範圍存專案根目錄 .mcp.json（官方 MCP 文件 installation scopes）
  files="${HOME}/.claude/settings.json
${HOME}/.claude.json
${project_root}/.claude/settings.json
${project_root}/.claude/settings.local.json
${project_root}/.mcp.json"
else
  # `|| true` 放在 $() 裡：macOS 受保護目錄（Library/Group Containers 等）會讓 find 回 1，
  # 若放外面用 `|| files=""` 會把已找到的結果一起清空（實測踩到）
  # 連 bootstrap／手動改 settings 前留下的備份（settings*.json.bak-*）一起掃：機密常跟著備份留在磁碟上
  files="$(/usr/bin/find "${HOME}" -maxdepth 5 \( -path '*/.claude/settings*.json' -o -path '*/.claude/settings*.json.bak-*' -o -name '.mcp.json' \) -not -path '*/node_modules/*' 2>/dev/null || true)
${HOME}/.claude.json"
fi

# 類型標籤|ERE 正則。新增類型照同格式加一行；先用正反樣本實測（hooks/README.md §7 離線測試）。
PATTERNS='Anthropic/OpenAI key|(^|[^A-Za-z0-9])sk-[A-Za-z0-9_-]{20,}
GitHub token|gh[pousr]_[A-Za-z0-9]{30,}
GitHub fine-grained PAT|github_pat_[A-Za-z0-9_]{30,}
AWS access key|AKIA[0-9A-Z]{16}
npm token|npm_[A-Za-z0-9]{30,}
Slack token|xox[abprs]-[A-Za-z0-9-]{10,}
Bearer token|Bearer [A-Za-z0-9._~+/-]{16,}
URL 內嵌帳密|://[^/:@[:space:]"]+:[^/@[:space:]"$]+@
npm _authToken|_authToken=[^[:space:]"$]+
GitLab token|glpat-[A-Za-z0-9_-]{20,}
Google API key|AIza[0-9A-Za-z_-]{35}
curl -u 帳密|curl[^"]*[[:space:]](-u|--user)[[:space:]]+[^[:space:]":$*]+:[^[:space:]"$*]+
PGPASSWORD|PGPASSWORD=[^[:space:]"$*]+
通用 KEY／TOKEN 變數|(API_KEY|APIKEY|ACCESS_TOKEN|AUTH_TOKEN|SECRET_KEY|CLIENT_SECRET|PASSWORD)=[^[:space:]"$*]{8,}
--token 參數|--(token|api-key|password)[= ][^[:space:]"$*-][^[:space:]"$*]{7,}'

hits=""
scanned=0
while IFS= read -r f; do
  [ -n "${f}" ] && [ -f "${f}" ] || continue
  scanned=$((scanned + 1))
  while IFS='|' read -r label regex; do
    [ -n "${regex}" ] || continue
    # 只取行號（cut -d: -f1），命中內容不進變數、不進輸出
    lines="$(grep -nE -- "${regex}" "${f}" 2>/dev/null | cut -d: -f1 | paste -sd, -)" || lines=""
    # 用 if 不用 `&&`：bash 3.2 下 set -e 對迴圈尾端失敗的 && 判定不可靠
    if [ -n "${lines}" ]; then
      hits="${hits}- ${f} 第 ${lines} 行：疑似 ${label}
"
    fi
  done <<EOF
${PATTERNS}
EOF
done <<EOF
${files}
EOF

if [ -z "${hits}" ]; then
  # hook 模式乾淨＝零輸出（不吃 token）；--all 給人看，要有結論行
  [ "${mode}" = "all" ] && printf '✅ 機密掃描：%s 個設定檔，零命中\n' "${scanned}"
  exit 0
fi

printf '%s\n' "🔐 機密掃描命中（只列位置，未印內容）："
printf '%s' "${hits}"
printf '%s\n' "請先告訴使用者，並依 rules/KNOWN_ISSUES.md §1「settings 明文機密」條處置：刪該行規則＋到服務商撤銷重發；讀檔時不要把機密值複述進對話。"
exit 0
