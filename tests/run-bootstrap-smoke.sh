#!/bin/bash
# run-bootstrap-smoke.sh — bootstrap.sh 冒煙測試：每一案都在全新的暫存目錄裡跑（假 HOME、假母本目錄、假專案），
#   檢查連結建得對、該保留的沒被動、該停下的有停下而且沒改到任何檔。
# 用法：bash tests/run-bootstrap-smoke.sh（任何位置皆可）。全部符合＝exit 0；有不符＝列出並 exit 1。
#   預設用 /bin/bash 執行 bootstrap.sh（macOS 上＝內建 bash 3.2，也是使用者實際跑的版本）；
#   要換直譯器：SMOKE_BASH=<路徑> bash tests/run-bootstrap-smoke.sh。
# 安全：每次呼叫 bootstrap 前都斷言 HOME 與 PERSONAL_SETTINGS_DIR 指向本次的暫存目錄，不是就中止——
#   絕不碰呼叫者真正的 ~/.claude、個人層母本或任何專案。bootstrap 建的連結會指向本 repo 的 rules/、hooks/、
#   skills/、agents/（只讀，不改 repo 內容）。
# CI：.github/workflows/shell-checks.yml（Linux 與 macOS 各跑一次）。
# 寫法限制：bash 3.2 相容（變數一律 ${VAR}、不用關聯陣列與 mapfile）。

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BOOT="${ROOT}/bootstrap.sh"
SMOKE_BASH="${SMOKE_BASH:-/bin/bash}"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/bootstrap-smoke.XXXXXX")" || { echo "❌ 建不了暫存目錄" >&2; exit 1; }
WORK="$(cd "${WORK}" && pwd)"
trap 'rm -rf "${WORK}"' EXIT

pass=0
fail=0
CASE=""
C=""
OUT=""
CODE=0

ok() { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); printf '❌ [%s] %s\n' "${CASE}" "$1"; }

# new_case <名稱>：建本案的乾淨目錄（home/.claude、ps＝母本目錄、proj＝目標專案）
new_case() {
  CASE="$1"
  C="${WORK}/${CASE}"
  mkdir -p "${C}/home/.claude" "${C}/ps" "${C}/proj"
}

# boot [參數…]：在 ${C} 底下、用本案的假 HOME 與母本目錄跑 bootstrap；輸出存 OUT、退出碼存 CODE
# BOOT_PSD 可覆寫母本目錄（給相對路徑案用）；預設 ${C}/ps
boot() {
  local psd="${BOOT_PSD:-${C}/ps}"
  local psd_abs
  case "${psd}" in /*) psd_abs="${psd}" ;; *) psd_abs="${C}/${psd}" ;; esac
  # 安全斷言：兩個變數都必須落在本次暫存目錄裡
  case "${C}/home" in "${WORK}"/*) ;; *) echo "❌ 安全斷言失敗：HOME 不在暫存目錄（${C}/home）" >&2; exit 2 ;; esac
  case "${psd_abs}" in "${WORK}"/*) ;; *) echo "❌ 安全斷言失敗：PERSONAL_SETTINGS_DIR 不在暫存目錄（${psd_abs}）" >&2; exit 2 ;; esac
  # XDG_CONFIG_HOME、系統 gitconfig 也清掉：git 會從那裡讀全域忽略規則，跑測試那台機器的設定不能影響「備份有沒有被忽略」的結果
  OUT="$(cd "${C}" && env -u XDG_CONFIG_HOME GIT_CONFIG_NOSYSTEM=1 HOME="${C}/home" PERSONAL_SETTINGS_DIR="${psd}" "${SMOKE_BASH}" "${BOOT}" "$@" 2>&1)"
  CODE=$?
}

# snapshot <目錄>：路徑＋型態＋（連結目標／檔案內容雜湊），用來證明「沒改到任何檔」
snapshot() {
  find "$1" -print 2>/dev/null | LC_ALL=C sort | while IFS= read -r p; do
    if [ -L "${p}" ]; then printf 'L %s -> %s\n' "${p}" "$(readlink "${p}")"
    elif [ -d "${p}" ]; then printf 'D %s\n' "${p}"
    else printf 'F %s %s\n' "${p}" "$(cksum < "${p}")"
    fi
  done
}

expect_code() { if [ "${CODE}" -eq "$1" ]; then ok; else bad "退出碼預期 $1、實際 ${CODE}；輸出：$(printf '%s' "${OUT}" | tail -3)"; fi; }
expect_fail() { if [ "${CODE}" -ne 0 ]; then ok; else bad "預期非 0 退出碼、實際 0"; fi; }
expect_link() {  # <連結> <預期目標>：是 symlink、指向預期目標、而且目標存在
  if [ -L "$1" ] && [ "$(readlink "$1")" = "$2" ] && [ -e "$1" ]; then ok
  else bad "$1 應是指向 $2 的有效連結（實際：$( [ -L "$1" ] && readlink "$1" || echo 不是連結)）"; fi
}
expect_real_file() { if [ -f "$1" ] && [ ! -L "$1" ]; then ok; else bad "$1 應是真檔"; fi; }
expect_absent() { if [ ! -e "$1" ] && [ ! -L "$1" ]; then ok; else bad "$1 應不存在"; fi; }
# 用字串比對、不經 pipe：pipefail 下 printf | grep -q 會因 SIGPIPE 有競態（SC2337）
expect_out() { if [[ "${OUT}" == *"$1"* ]]; then ok; else bad "輸出應含「$1」"; fi; }
expect_no_out() { if [[ "${OUT}" == *"$1"* ]]; then bad "輸出不應含「$1」"; else ok; fi; }
# write_settings <jq 過濾式>：把 user-settings-fragment.json（去掉 _comment、再套過濾式）寫成本案的假 settings.json。
#   allow 裡的 /agent-relay-kit/ 先換成本 repo 實際的資料夾名，跟 bootstrap.sh 第 6 步的比對做同樣替換——
#   不換的話，repo 放在別的資料夾名（例：worktree）時，「已合併」的情境會被誤判成缺項（假失敗）。
REPO_NAME="$(basename "${ROOT}")"
write_settings() {
  jq --arg repo "${REPO_NAME}" \
    "del(._comment) | .permissions.allow |= map(gsub(\"/agent-relay-kit/\"; \"/\" + \$repo + \"/\")) | $1" \
    "${ROOT}/user-settings-fragment.json" > "${C}/home/.claude/settings.json"
}
count_bak() { find "${C}" -name '*.bak-*' 2>/dev/null | wc -l | tr -d ' '; }
has_match() { [ -n "$(find "$1" -maxdepth 1 -name "$2" -print 2>/dev/null | head -1)" ]; }  # <目錄> <glob>：該層有符合的檔名

# 版控模式的母本：ps/_global.md、ps/demo/{PERSONAL.md,settings.local.json,NOTE.md,deploy-target.default}
seed_vcs() {
  printf '# 全域層母本\n' > "${C}/ps/_global.md"
  mkdir -p "${C}/ps/demo"
  printf '# demo 個人層母本\n' > "${C}/ps/demo/PERSONAL.md"
  printf '{}\n' > "${C}/ps/demo/settings.local.json"
  printf '# 專案層筆記\n' > "${C}/ps/demo/NOTE.md"
  printf '%s\n' "${C}/proj" > "${C}/ps/demo/deploy-target.default"
}

# ───────────────────────────────────────────────────────────── 1. 範本模式首次佈署
new_case template-first
boot demo "${C}/proj"
expect_code 0
H="${C}/home/.claude"
expect_real_file "${H}/personal/_global.md"
expect_real_file "${H}/personal/demo.md"
if cmp -s "${H}/personal/_global.md" "${ROOT}/templates/PERSONAL_GLOBAL.template.md"; then ok; else bad "_global.md 應與範本相同"; fi
if cmp -s "${H}/personal/demo.md" "${ROOT}/templates/PERSONAL_PROJECT.template.md"; then ok; else bad "demo.md 應與範本相同"; fi
if grep -qxF '@~/.claude/personal/_global.md' "${H}/CLAUDE.md" 2>/dev/null; then ok; else bad "使用者層 CLAUDE.md 應含 import 那一行"; fi
expect_link "${H}/agent-relay-rules" "${ROOT}/rules"
expect_link "${H}/agent-relay-hooks" "${ROOT}/hooks"
expect_link "${H}/skills/ko" "${ROOT}/skills/ko"
expect_link "${H}/agents/code-reviewer.md" "${ROOT}/agents/code-reviewer.md"
expect_absent "${C}/proj/.claude/rules"
expect_out "settings.json 不存在"

# 1-1. 範本模式重跑：使用者改過的個人層真檔不覆蓋、整體冪等
#   （有設 PERSONAL_SETTINGS_DIR 時，範本模式＋已有真檔會被「疑似漏了 --adopt」預檢擋下，所以重跑要帶 --no-adopt）
printf '\n使用者自己加的偏好\n' >> "${H}/personal/demo.md"
edited="$(cksum < "${H}/personal/demo.md")"
snap_before="$(snapshot "${C}")"
boot --no-adopt demo "${C}/proj"
expect_code 0
if [ "$(cksum < "${H}/personal/demo.md")" = "${edited}" ]; then ok; else bad "改過的個人層真檔被覆蓋"; fi
if [ "$(snapshot "${C}")" = "${snap_before}" ]; then ok; else bad "範本模式重跑後檔案樹應完全相同"; fi

# ───────────────────────────────────────────────────────────── 2. 版控模式首次佈署（目標路徑讀 deploy-target.default）
new_case vcs-first
seed_vcs
boot demo
expect_code 0
H="${C}/home/.claude"
expect_link "${H}/personal/_global.md" "${C}/ps/_global.md"
expect_link "${H}/personal/demo.md" "${C}/ps/demo/PERSONAL.md"
expect_link "${C}/proj/.claude/settings.local.json" "${C}/ps/demo/settings.local.json"
expect_link "${C}/proj/.claude/project-rules/NOTE.md" "${C}/ps/demo/NOTE.md"
expect_absent "${C}/proj/.claude/project-rules/PERSONAL.md"

# ───────────────────────────────────────────────────────────── 3. 冪等：同參數再跑一次
bak_before="$(count_bak)"
snap_before="$(snapshot "${C}")"
boot demo
expect_code 0
if [ "$(count_bak)" = "${bak_before}" ]; then ok; else bad "重跑不應新增 .bak-*（前 ${bak_before}、後 $(count_bak)）"; fi
expect_no_out "🔗 建立"
expect_no_out "📦"
if [ "$(snapshot "${C}")" = "${snap_before}" ]; then ok; else bad "重跑後檔案樹應完全相同"; fi

# ───────────────────────────────────────────────────────────── 4. --adopt 收編既有個人層真檔
new_case adopt
printf '# 我原本的個人層\n' > "${C}/ps/.keep"
mkdir -p "${C}/home/.claude/personal"
printf '# 我原本的個人層\n' > "${C}/home/.claude/personal/demo.md"
boot --adopt demo "${C}/proj"
expect_code 0
if cmp -s "${C}/ps/demo/PERSONAL.md" "${C}/ps/.keep"; then ok; else bad "母本 PERSONAL.md 應是原真檔內容"; fi
if [ "$(cat "${C}/ps/demo/deploy-target.default" 2>/dev/null)" = "${C}/proj" ]; then ok; else bad "deploy-target.default 應為 ${C}/proj（實際：$(cat "${C}/ps/demo/deploy-target.default" 2>/dev/null)）"; fi
expect_link "${C}/home/.claude/personal/demo.md" "${C}/ps/demo/PERSONAL.md"
if has_match "${C}/home/.claude/personal" 'demo.md.bak-*'; then ok; else bad "原真檔應備份成 demo.md.bak-*"; fi

# ───────────────────────────────────────────────────────────── 5. 舊版 <專案>/.claude/rules 連結（指向本 repo）→ 移除
new_case old-rules-link
mkdir -p "${C}/proj/.claude"
ln -s "${ROOT}/rules" "${C}/proj/.claude/rules"
boot --no-adopt demo "${C}/proj"
expect_code 0
expect_absent "${C}/proj/.claude/rules"
expect_out "移除舊版連結"

# ───────────────────────────────────────────────────────────── 6. 專案自有 .claude/rules 真資料夾 → 原封不動、不備份
new_case own-rules-dir
mkdir -p "${C}/proj/.claude/rules/sub"
printf -- '---\npaths: ["app/**"]\n---\n專案自己的規則\n' > "${C}/proj/.claude/rules/models.md"
printf 'x\n' > "${C}/proj/.claude/rules/sub/a.md"
own_before="$(snapshot "${C}/proj/.claude/rules")"
boot --no-adopt demo "${C}/proj"
expect_code 0
if [ "$(snapshot "${C}/proj/.claude/rules")" = "${own_before}" ]; then ok; else bad "專案自有 .claude/rules 內容被改動"; fi
if has_match "${C}/proj/.claude" 'rules.bak-*'; then bad "專案自有 .claude/rules 不應被備份"; else ok; fi

# ───────────────────────────────────────────────────────────── 7. 舊 hooks 入口：settings 還在用 → 保留
new_case old-hooks-kept
ln -s "${ROOT}/hooks" "${C}/home/.claude/workflow-hooks"
printf '{"hooks":{"PreToolUse":[{"hooks":[{"command":"\\"$HOME/.claude/workflow-hooks/bash-guard.sh\\""}]}]}}\n' > "${C}/home/.claude/settings.json"
boot --no-adopt demo "${C}/proj"
expect_code 0
expect_link "${C}/home/.claude/workflow-hooks" "${ROOT}/hooks"
expect_out "先保留"
expect_out "還沒合併"
expect_out 'hooks.PreToolUse："$HOME/.claude/agent-relay-hooks/bash-guard.sh"'

# ───────────────────────────────────────────────────────────── 8. 舊 hooks 入口：settings 已改用新入口 → 收掉；片段合併後無警告
write_settings '.'
boot --no-adopt demo "${C}/proj"
expect_code 0
expect_absent "${C}/home/.claude/workflow-hooks"
expect_out "移除舊入口"
expect_no_out "還沒合併"
expect_out "已包含 user-settings-fragment.json 的三個鍵"

# ───────────────────────────────────────────────────────────── 9. 相對路徑（母本目錄與目標都相對）→ 轉絕對，連結有效
new_case relative-paths
seed_vcs
BOOT_PSD="ps" boot demo proj
expect_code 0
expect_link "${C}/home/.claude/personal/demo.md" "${C}/ps/demo/PERSONAL.md"
expect_link "${C}/home/.claude/personal/_global.md" "${C}/ps/_global.md"
expect_link "${C}/proj/.claude/settings.local.json" "${C}/ps/demo/settings.local.json"

# ───────────────────────────────────────────────────────────── 10. 死連結：只列指向本 repo 的、不刪任何一條
new_case dead-links
mkdir -p "${C}/home/.claude/skills"
ln -s "${ROOT}/skills/zz-removed-skill" "${C}/home/.claude/skills/zz-removed-skill"
ln -s "/nonexistent/elsewhere" "${C}/home/.claude/skills/zz-other"
boot --no-adopt demo "${C}/proj"
expect_code 0
expect_out "zz-removed-skill"
expect_no_out "zz-other"
if [ -L "${C}/home/.claude/skills/zz-removed-skill" ] && [ -L "${C}/home/.claude/skills/zz-other" ]; then ok; else bad "死連結不應被刪"; fi

# ───────────────────────────────────────────────────────────── 11～14. 該停下的情境：退出碼非 0、整個案目錄沒有任何變動
stop_case() {  # <案名> <準備函式> <bootstrap 參數…>
  local name="$1" prep="$2"
  shift 2
  new_case "${name}"
  "${prep}"
  local before
  before="$(snapshot "${C}")"
  boot "$@"
  expect_fail
  if [ "$(snapshot "${C}")" = "${before}" ]; then ok; else bad "停下的情境不應改動任何檔"; fi
}
prep_dead_global() {  # 母本有 demo、沒有 _global.md；個人層 _global.md 是死連結
  mkdir -p "${C}/ps/demo" "${C}/home/.claude/personal"
  printf '# demo\n' > "${C}/ps/demo/PERSONAL.md"
  ln -s "${C}/gone/_global.md" "${C}/home/.claude/personal/_global.md"
}
prep_missing_adopt() {  # 有母本目錄但沒有 demo；個人層 demo.md 已是真檔
  mkdir -p "${C}/home/.claude/personal"
  printf '# 舊真檔\n' > "${C}/home/.claude/personal/demo.md"
}
prep_none() { :; }

# 目標路徑寫 ${WORK}/<案名>/…：參數在 new_case 之前展開，不能用 ${C}
stop_case stop-dead-global prep_dead_global demo "${WORK}/stop-dead-global/proj"
expect_out "預檢失敗"
stop_case stop-missing-adopt prep_missing_adopt demo "${WORK}/stop-missing-adopt/proj"
expect_out "沒有帶 --adopt"
stop_case stop-bad-name prep_none "../x" "${WORK}/stop-bad-name/proj"
expect_out "不合法"
stop_case stop-no-target prep_none demo "${WORK}/stop-no-target/nope"
expect_out "目標專案目錄不存在"

# ───────────────────────────────────────────────────────────── 15. 同名 skill 已指向別處且目標有效 → 只警告、不覆蓋、不備份
new_case skill-collision
mkdir -p "${C}/home/.claude/skills" "${C}/elsewhere/ko"
ln -s "${C}/elsewhere/ko" "${C}/home/.claude/skills/ko"
boot --no-adopt demo "${C}/proj"
expect_code 0
expect_link "${C}/home/.claude/skills/ko" "${C}/elsewhere/ko"
expect_out "已指向別處"
if has_match "${C}/home/.claude/skills" 'ko.bak-*'; then bad "指向別處的有效連結不應被備份"; else ok; fi
expect_link "${C}/home/.claude/skills/setup" "${ROOT}/skills/setup"

# ───────────────────────────────────────────────────────────── 16. 同名 skill 是指向別處的死連結 → 備份後換成本 repo 的連結
new_case skill-dead-elsewhere
mkdir -p "${C}/home/.claude/skills"
ln -s "/nonexistent/ko" "${C}/home/.claude/skills/ko"
boot --no-adopt demo "${C}/proj"
expect_code 0
expect_link "${C}/home/.claude/skills/ko" "${ROOT}/skills/ko"
expect_no_out "已指向別處"
if has_match "${C}/home/.claude/skills" 'ko.bak-*'; then ok; else bad "死連結應備份成 ko.bak-*"; fi

# ───────────────────────────────────────────────────────────── 16-1. 同名 skill 是真資料夾 → 只警告、不備份、不建連結；移走後重跑才建
new_case skill-real-dir
mkdir -p "${C}/home/.claude/skills/ko"
printf -- '---\nname: ko\n---\n使用者自己的 ko\n' > "${C}/home/.claude/skills/ko/SKILL.md"
boot --no-adopt demo "${C}/proj"
expect_code 0
expect_out "是真資料夾"
if [ -d "${C}/home/.claude/skills/ko" ] && [ ! -L "${C}/home/.claude/skills/ko" ]; then ok; else bad "ko 應仍是真資料夾"; fi
if grep -q '使用者自己的 ko' "${C}/home/.claude/skills/ko/SKILL.md" 2>/dev/null; then ok; else bad "ko/SKILL.md 內容應原封不動"; fi
if has_match "${C}/home/.claude/skills" 'ko.bak-*'; then bad "真資料夾不應備份成 ko.bak-*（備份會被當成另一支 skill 載入）"; else ok; fi
expect_link "${C}/home/.claude/skills/setup" "${ROOT}/skills/setup"
mv "${C}/home/.claude/skills/ko" "${C}/moved-ko"
boot --no-adopt demo "${C}/proj"
expect_code 0
expect_link "${C}/home/.claude/skills/ko" "${ROOT}/skills/ko"
expect_no_out "是真資料夾"

# ───────────────────────────────────────────────────────────── 16-1a. 使用者層連結指向另一份本 repo clone（生效副本／開發副本切換）→ 直接改指、不留備份
# fake_kit <根目錄>：建一份帶標記檔（bootstrap.sh、user-settings-fragment.json、rules/）的假 clone，含 ko、setup、code-reviewer
fake_kit() {
  mkdir -p "$1/rules" "$1/hooks" "$1/skills/ko" "$1/skills/setup" "$1/agents"
  : > "$1/bootstrap.sh"
  printf '{}\n' > "$1/user-settings-fragment.json"
  : > "$1/agents/code-reviewer.md"
}
new_case relink-other-clone
K="${C}/other/agent-relay-kit"
fake_kit "${K}"
mkdir -p "${C}/home/.claude/skills" "${C}/home/.claude/agents"
ln -s "${K}/rules" "${C}/home/.claude/agent-relay-rules"
ln -s "${K}/hooks" "${C}/home/.claude/agent-relay-hooks"
ln -s "${K}/skills/ko" "${C}/home/.claude/skills/ko"
ln -s "${K}/skills/setup" "${C}/home/.claude/skills/setup"
ln -s "${K}/agents/code-reviewer.md" "${C}/home/.claude/agents/code-reviewer.md"
boot --no-adopt demo "${C}/proj"
expect_code 0
expect_link "${C}/home/.claude/agent-relay-rules" "${ROOT}/rules"
expect_link "${C}/home/.claude/agent-relay-hooks" "${ROOT}/hooks"
expect_link "${C}/home/.claude/skills/ko" "${ROOT}/skills/ko"
expect_link "${C}/home/.claude/skills/setup" "${ROOT}/skills/setup"
expect_link "${C}/home/.claude/agents/code-reviewer.md" "${ROOT}/agents/code-reviewer.md"
expect_out "🔁 改指"
expect_out "原本指向另一份 clone：${K}"
expect_no_out "已指向別處"
if [ -z "$(find "${C}/home/.claude" -name '*.bak-*' -print 2>/dev/null | head -1)" ]; then ok; else bad "改指不應留下任何 .bak 備份"; fi
if [ -f "${K}/bootstrap.sh" ] && [ -d "${K}/skills/ko" ]; then ok; else bad "另一份 clone 的檔不應被動到"; fi
boot --no-adopt demo "${C}/proj"   # 冪等：重跑不再改指
expect_code 0
expect_no_out "🔁 改指"

# ───────────────────────────────────────────────────────────── 16-1b. 標記檔不齊（只像、不是本 repo）→ 照舊只警告、不覆蓋
new_case relink-not-kit
K="${C}/lookalike/agent-relay-kit"
fake_kit "${K}"
rm "${K}/user-settings-fragment.json"
mkdir -p "${C}/home/.claude/skills"
ln -s "${K}/skills/ko" "${C}/home/.claude/skills/ko"
boot --no-adopt demo "${C}/proj"
expect_code 0
expect_link "${C}/home/.claude/skills/ko" "${K}/skills/ko"
expect_out "已指向別處"
expect_no_out "🔁 改指"

# ───────────────────────────────────────────────────────────── 16-2～16-5. 專案裡的備份有沒有被 gitignore → 沒有才警告
# prep_bak <忽略規則或空字串> [nogit]：版控模式母本＋專案原本有一份 settings.local.json 真檔（bootstrap 會備份它）
prep_bak() {
  seed_vcs
  if [ "${2:-}" != "nogit" ]; then git -C "${C}/proj" init -q; fi
  if [ -n "$1" ]; then printf '%s\n' "$1" > "${C}/proj/.gitignore"; fi
  mkdir -p "${C}/proj/.claude"
  printf '{"note":"專案原本的真檔"}\n' > "${C}/proj/.claude/settings.local.json"
}
BAK_WARN="沒有被 gitignore"

new_case bak-git-unignored
prep_bak ""
boot demo
expect_code 0
if has_match "${C}/proj/.claude" 'settings.local.json.bak-*'; then ok; else bad "應產生 settings.local.json.bak-*"; fi
expect_out "${BAK_WARN}"

new_case bak-git-ignored
prep_bak '*.bak-*'
boot demo
expect_code 0
if has_match "${C}/proj/.claude" 'settings.local.json.bak-*'; then ok; else bad "應產生 settings.local.json.bak-*"; fi
expect_no_out "${BAK_WARN}"

new_case bak-git-claude-dir-ignored
prep_bak '.claude/'
boot demo
expect_code 0
expect_no_out "${BAK_WARN}"

new_case bak-not-git
prep_bak "" nogit
boot demo
expect_code 0
if has_match "${C}/proj/.claude" 'settings.local.json.bak-*'; then ok; else bad "應產生 settings.local.json.bak-*"; fi
expect_no_out "${BAK_WARN}"

# 16-6. worktree 裡的設定快照（bootstrap 第 4 步）被備份、沒被忽略 → 也要警告
new_case bak-worktree
seed_vcs
git -C "${C}/proj" init -q
git -C "${C}/proj" -c user.name=smoke -c user.email=smoke@example.invalid commit -q --allow-empty -m init
git -C "${C}/proj" worktree add -q -b wt "${C}/proj/.claude/worktrees/w1" 2>/dev/null
mkdir -p "${C}/proj/.claude/worktrees/w1/.claude"
printf '{"note":"worktree 快照"}\n' > "${C}/proj/.claude/worktrees/w1/.claude/settings.local.json"
boot demo
expect_code 0
expect_link "${C}/proj/.claude/worktrees/w1/.claude/settings.local.json" "${C}/ps/demo/settings.local.json"
if has_match "${C}/proj/.claude/worktrees/w1/.claude" 'settings.local.json.bak-*'; then ok; else bad "worktree 應產生 settings.local.json.bak-*"; fi
expect_out "${BAK_WARN}"

# ───────────────────────────────────────────────────────────── 17. settings 只合併了一部分 → 逐項列出缺的、不列已合併的
new_case settings-partial
write_settings '.permissions.ask -= ["Bash(gem install *)"] | del(.hooks.PreToolUse)'
boot --no-adopt demo "${C}/proj"
expect_code 0
expect_out "還沒合併"
expect_out "permissions.ask：Bash(gem install *)"
expect_out 'hooks.PreToolUse："$HOME/.claude/agent-relay-hooks/bash-guard.sh"'
expect_no_out "permissions.allow："
expect_no_out "hooks.PostCompact："
expect_no_out "已包含"

# ───────────────────────────────────────────────────────────── 18. settings 不是合法 JSON → 提醒修好，退回關鍵字粗檢查
new_case settings-invalid-json
printf '{ not json\n' > "${C}/home/.claude/settings.json"
boot --no-adopt demo "${C}/proj"
expect_code 0
expect_out "不是合法 JSON"
expect_out "沒有走"
expect_out "缺少 Read 允許規則"

# ───────────────────────────────────────────────────────────── 19. 印出的合併指令：貼上後補齊缺項、既有設定保留、有備份、重複套用不變
# paste_line <開頭字樣>：從 bootstrap 輸出取出那一行合併指令（去掉縮排），照使用者貼到終端機的方式執行
paste_line() {
  local line
  line="$(printf '%s\n' "${OUT}" | sed -n "s/^   \($1.*\)$/\1/p" | head -1)"
  if [ -z "${line}" ]; then bad "輸出應有以「$1」開頭的合併指令"; return 1; fi
  ok
  /bin/bash -c "${line}" >/dev/null 2>&1 || bad "合併指令執行失敗：${line}"
}
new_case settings-merge-paste
S="${C}/home/.claude/settings.json"
write_settings '.permissions.ask -= ["Bash(gem install *)"] | del(.hooks.PreToolUse) | .model = "keep-me" | .permissions.ask += ["Bash(mine *)"] | .hooks.Stop = [{"hooks":[{"type":"command","command":"my-own.sh"}]}]'
boot --no-adopt demo "${C}/proj"
expect_out "要一次補齊"
paste_line "cp '" || true
if jq -e . "${S}" >/dev/null 2>&1; then ok; else bad "合併後應是合法 JSON"; fi
if [ "$(jq -r '.model' "${S}")" = "keep-me" ]; then ok; else bad "既有的 model 應保留"; fi
if jq -e '.permissions.ask | index("Bash(mine *)")' "${S}" >/dev/null; then ok; else bad "既有的 ask 應保留"; fi
if jq -e '.hooks.Stop[0].hooks[0].command == "my-own.sh"' "${S}" >/dev/null; then ok; else bad "既有的 Stop hook 應保留"; fi
if has_match "${C}/home/.claude" 'settings.json.bak-*'; then ok; else bad "應產生 settings.json.bak-*"; fi
boot --no-adopt demo "${C}/proj"
expect_out "已包含 user-settings-fragment.json 的三個鍵"
cp "${S}" "${C}/once.json"
jq --arg repo "${REPO_NAME}" --slurpfile frag "${ROOT}/user-settings-fragment.json" -f "${ROOT}/tools/merge-user-settings.jq" "${C}/once.json" > "${C}/twice.json"
if cmp -s <(jq -S . "${C}/once.json") <(jq -S . "${C}/twice.json"); then ok; else bad "重複套用應不變（不加出重複項）"; fi
if [ "$(jq '[.permissions.ask[]] | length' "${S}")" = "$(jq '[.permissions.ask[]] | unique | length' "${S}")" ]; then ok; else bad "ask 不應有重複項"; fi

# ───────────────────────────────────────────────────────────── 20. settings.json 不存在：印出的建立指令貼上後，重跑顯示已齊全、沒有 _comment
new_case settings-create-paste
boot --no-adopt demo "${C}/proj"
expect_out "settings.json 不存在"
paste_line "mkdir -p '" || true
if jq -e 'has("_comment") | not' "${C}/home/.claude/settings.json" >/dev/null 2>&1; then ok; else bad "建立的 settings 應是合法 JSON 且沒有 _comment"; fi
boot --no-adopt demo "${C}/proj"
expect_out "已包含 user-settings-fragment.json 的三個鍵"
expect_no_out "要一次補齊"

# ─────────────────────────────────────────────────────────────
interp="$("${SMOKE_BASH}" -c 'echo "${BASH_VERSION}"' 2>/dev/null)"
if [ "${fail}" -eq 0 ]; then
  echo "✅ bootstrap 冒煙測試：${pass} 項斷言全部符合（bootstrap 以 ${SMOKE_BASH} ${interp} 執行）"
  exit 0
fi
echo "❌ bootstrap 冒煙測試：${pass} 項符合、${fail} 項不符（bootstrap 以 ${SMOKE_BASH} ${interp} 執行）"
exit 1
