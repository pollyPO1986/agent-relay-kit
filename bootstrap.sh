#!/usr/bin/env bash
# bootstrap.sh — 把 agent-relay-kit 的制度檔以 symlink 佈署回專案定位（冪等、可重跑、多專案）
# 用法：
#   ./bootstrap.sh <專案名> [目標路徑]
#     - 目標路徑省略時讀 <母本目錄>/<專案名>/deploy-target.default（一行＝該專案主 repo 路徑）
#     - <母本目錄>/<專案名>/ 不存在＝「範本模式」：必須給目標路徑；個人層自 templates/ 複製成真檔
#   ./bootstrap.sh --adopt <專案名> <目標路徑>
#     - 一鍵收編：在母本目錄建 <專案名>/，個人層已有真檔就搬進去當 PERSONAL.md、沒有就從範本建，
#       寫 deploy-target.default，再照一般流程佈署（真檔備份成 .bak-*、換成 symlink）。
#       必須先設 PERSONAL_SETTINGS_DIR；母本已有該專案、目標路徑不存在、個人層是 symlink → 報錯停下。
#   ./bootstrap.sh --no-adopt <專案名> <目標路徑>
#     - 明說「只要範本模式、不收編」。只有在下方「疑似漏了 --adopt」預檢擋下、而你確定不要收編時才需要。
#   不帶參數＝印本說明後退出（不預設任何專案）
#   專案名只收英數與 . _ -，不以 _ 或 . 開頭（會拿去組路徑）；PERSONAL_SETTINGS_DIR 與目標路徑給相對路徑時
#   先轉成絕對路徑再建連結（相對路徑的 symlink 會從連結所在位置算，變成死連結）。
#   環境變數 PERSONAL_SETTINGS_DIR＝個人層母本目錄（裡面放 _global.md 與 <專案名>/；預設 <本 repo>/projects，不存在＝範本模式）
#   目標路徑的讀取順序：參數 > <母本目錄>/<名>/deploy-target.<主機短名> > deploy-target.default（同一專案在多台機器路徑不同時用前者覆蓋）
#   預檢：動任何檔之前，若 ~/.claude/personal/ 底下有「照這次設定會被原地保留」的死連結 → 報錯停下（不靜默略過）。
#   預檢：設了 PERSONAL_SETTINGS_DIR、母本沒有該專案（＝範本模式）、~/.claude/personal/<專案名>.md 卻是真檔、
#         又沒帶 --adopt／--no-adopt → 疑似漏了 --adopt，報錯停下並印出兩種重跑指令。
#
# 佈署規則（<母本目錄>＝個人層母本目錄，見上方環境變數）：
#   【個人層，兩層】
#   <母本目錄>/_global.md        → ~/.claude/personal/_global.md（symlink）；不存在則自
#                                  templates/PERSONAL_GLOBAL.template.md 複製（已存在不覆蓋）
#   <母本目錄>/<名>/PERSONAL.md  → ~/.claude/personal/<名>.md（symlink）；不存在則自
#                                  templates/PERSONAL_PROJECT.template.md 複製（已存在不覆蓋）
#   ~/.claude/CLAUDE.md          ← 冪等追加一行 `@~/.claude/personal/_global.md`（不存在則建檔、不動其餘內容）
#   【專案層】
#   <母本目錄>/<名>/CLAUDE.md    → <目標>/CLAUDE.md（僅舊模式：專案 CLAUDE.md 尚未入專案版控時才有此母本）
#   <母本目錄>/<名>/settings.local.json → <目標>/.claude/settings.local.json（含各 worktree 複本接回）
#   <母本目錄>/<名>/其餘頂層 *.md → <目標>/.claude/project-rules/<檔名>（逐檔連結）
#   【通用層／使用者層，所有專案共用】
#   rules/                       → ~/.claude/agent-relay-rules（整夾連結；不放進專案的 .claude/rules——那是專案自己的，
#                                  而且 Claude Code 會在開場整夾載入。舊版建的 <目標>/.claude/rules → 本 repo rules/ 連結會被移除，
#                                  專案自己的 .claude/rules 真資料夾或指向別處的連結一律不碰）
#   skills/<名>/                 → ~/.claude/skills/<名>（逐夾連結；如 /ko、/setup、/audit-workflow）
#                                  同名位置是指向另一份本 repo clone 的連結（生效副本／開發副本切換）→ 直接改指、不備份
#                                  （rules、hooks、agents 也一樣；判斷靠標記檔，見 other_kit_root）；
#                                  同名位置已是指向別處、目標還在的連結（別的 skill 庫佈署的）→ 只警告、不覆蓋；
#                                  同名位置是真資料夾 → 只警告、不備份（備份留在 skills/ 會被當成另一支 skill 載入）
#   agents/<名>.md               → ~/.claude/agents/<名>.md（逐檔連結；如 code-reviewer）
#   hooks/                       → ~/.claude/agent-relay-hooks（整夾連結；settings 的 hook command 一律寫
#                                  "$HOME/.claude/agent-relay-hooks/<腳本>"，repo 放哪台機器、哪個位置都不用改設定。
#                                  舊入口 ~/.claude/workflow-hooks 在 ~/.claude/settings.json 不再提到它之後才移除）
#   結尾檢查 ~/.claude/settings.json（只警告、不改檔）：有 jq 時逐項比對 user-settings-fragment.json 的
#     permissions.allow、permissions.ask、hooks，列出還沒合併的項目；沒有 jq 或 settings 不是合法 JSON 時，
#     退回只檢查 hooks 是否走新入口、Read 允許規則是否已合併。
#   結尾列出使用者層（skills／agents／personal／agent-relay-*）指向本 repo 或母本目錄、但目標已不存在的死連結（只列、不刪）。
# 跑完後：到專案目錄開 Claude Code 打 /setup（首次填語言／筆記 profile／筆記位置）。
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -n "${PERSONAL_SETTINGS_DIR:-}" ]; then
  PROJECTS_SRC="環境變數 PERSONAL_SETTINGS_DIR"
else
  PROJECTS_SRC="預設值；這個 shell 沒有設 PERSONAL_SETTINGS_DIR"
fi
PROJECTS_DIR="${PERSONAL_SETTINGS_DIR:-${REPO_DIR}/projects}"
case "${PROJECTS_DIR}" in \~*) PROJECTS_DIR="${HOME}${PROJECTS_DIR#\~}" ;; esac
# symlink 的目標要是絕對路徑：給相對路徑會建出「從連結所在位置算」的死連結，畫面卻顯示建立成功
if [ -d "${PROJECTS_DIR}" ]; then
  PROJECTS_DIR="$(cd "${PROJECTS_DIR}" && pwd)"
else
  case "${PROJECTS_DIR}" in /*) ;; *) PROJECTS_DIR="$(pwd)/${PROJECTS_DIR}" ;; esac
fi
HOST_SHORT="$(hostname -s 2>/dev/null || echo unknown)"
STAMP="$(date +%Y%m%d-%H%M%S)"
PERSONAL_DIR="${HOME}/.claude/personal"

usage() {
  echo "用法：./bootstrap.sh <專案名> [目標路徑]" >&2
  echo "      ./bootstrap.sh --adopt <專案名> <目標路徑>   （一鍵收編／新增專案個人層，需先設 PERSONAL_SETTINGS_DIR）" >&2
  echo "      ./bootstrap.sh --no-adopt <專案名> <目標路徑>（確定只要範本模式、不收編；被「疑似漏了 --adopt」擋下時才用）" >&2
  echo "  目標路徑省略時讀 <母本目錄>/<專案名>/deploy-target.${HOST_SHORT}，再退回 deploy-target.default" >&2
  echo "  母本目錄＝${PROJECTS_DIR}（環境變數 PERSONAL_SETTINGS_DIR 可改）；底下沒有該專案＝範本模式，必須給目標路徑" >&2
  if [ -d "${PROJECTS_DIR}" ]; then
    echo "可用專案：" >&2
    # 只列資料夾（每個專案一個資料夾）；_ 開頭的是全域層等共用檔，不算專案
    for d in "${PROJECTS_DIR}"/*/; do
      [ -d "${d}" ] || continue
      d="${d%/}"
      case "$(basename "${d}")" in _*) continue ;; esac
      echo "  $(basename "${d}")" >&2
    done
  fi
}

die() {
  echo "❌ $*" >&2
  exit 1
}

# is_dead_link <路徑>：是 symlink、但指向的檔不存在
is_dead_link() {
  [ -L "$1" ] && [ ! -e "$1" ]
}

# ── 參數解析：[--adopt | --no-adopt] <專案名> [目標路徑]
ADOPT=0
NO_ADOPT=0
case "${1:-}" in
  --adopt) ADOPT=1; shift ;;
  --no-adopt) NO_ADOPT=1; shift ;;
esac
if [ $# -lt 1 ]; then
  usage
  exit 1
fi
PROJECT="$1"
TARGET="${2:-}"
# 專案名會拿去組路徑（母本資料夾、~/.claude/personal/<名>.md）：只收英數與 . _ -，不以 _ 或 . 開頭
# （_ 開頭是 _global.md 這類共用檔；含 / 或 .. 會跑出母本目錄）
case "${PROJECT}" in
  ''|_*|.*|*[!A-Za-z0-9._-]*)
    die "專案名「${PROJECT}」不合法：只能用英數與 . _ -，且不能以 _ 或 . 開頭（例：my-app、vue_nuxt.hw）" ;;
esac
PROJ="${PROJECTS_DIR}/${PROJECT}"
TEMPLATE_MODE=0

if [ -d "${PROJECTS_DIR}" ]; then PROJECTS_STATE="存在"; else PROJECTS_STATE="不存在"; fi
echo "ℹ️  母本目錄＝${PROJECTS_DIR}（來源：${PROJECTS_SRC}；${PROJECTS_STATE}）"

# ── --adopt 前提檢查（這段不改任何檔）
if [ "${ADOPT}" -eq 1 ]; then
  [ -n "${PERSONAL_SETTINGS_DIR:-}" ] || die "--adopt 要先設環境變數 PERSONAL_SETTINGS_DIR（個人層母本目錄），設好後開新 shell 或 source ~/.zshrc 再跑。"
  [ -d "${PROJECTS_DIR}" ] || die "母本目錄不存在：${PROJECTS_DIR}"
  [ -n "${TARGET}" ] || die "--adopt 必須給目標路徑：./bootstrap.sh --adopt ${PROJECT} <專案主 repo 路徑>"
  [ ! -e "${PROJ}" ] || die "${PROJ} 已存在＝已收編過；要重新佈署請改跑 ./bootstrap.sh ${PROJECT}"
  if [ -L "${PERSONAL_DIR}/${PROJECT}.md" ]; then
    die "${PERSONAL_DIR}/${PROJECT}.md 是 symlink（指向 $(readlink "${PERSONAL_DIR}/${PROJECT}.md")），不是可收編的真檔。若是死連結或指錯地方，先 rm 掉它再重跑 --adopt（會從範本新建）。"
  fi
elif [ ! -d "${PROJ}" ]; then
  if [ -z "${TARGET}" ]; then
    echo "❌ ${PROJECTS_DIR}/ 底下沒有「${PROJECT}」，且未給目標路徑。" >&2
    usage
    exit 1
  fi
  TEMPLATE_MODE=1
  echo "ℹ️  ${PROJ}/ 不存在 → 範本模式（個人層自 templates/ 複製成真檔）"
fi

if [ -z "${TARGET}" ]; then
  if [ -f "${PROJ}/deploy-target.${HOST_SHORT}" ]; then
    TARGET="$(head -n1 "${PROJ}/deploy-target.${HOST_SHORT}")"
    echo "ℹ️  目標路徑取自 deploy-target.${HOST_SHORT}（主機覆蓋）"
  elif [ -f "${PROJ}/deploy-target.default" ]; then
    TARGET="$(head -n1 "${PROJ}/deploy-target.default")"
  else
    echo "❌ 未指定目標路徑，且 ${PROJ}/deploy-target.default（或 deploy-target.${HOST_SHORT}）不存在（建一個、內容一行＝該專案主 repo 路徑）" >&2
    exit 1
  fi
fi
case "${TARGET}" in "~"*) TARGET="${HOME}${TARGET#\~}" ;; esac

if [ ! -d "${TARGET}" ]; then
  echo "❌ 目標專案目錄不存在：${TARGET}" >&2
  exit 1
fi
TARGET="$(cd "${TARGET}" && pwd)"   # 同 PROJECTS_DIR：相對路徑轉絕對，連結與 deploy-target 才不會依執行位置而變

# ── 預檢：個人層走「自範本複製（已存在不覆蓋）」的那幾個檔，若是死連結＝會被原地保留、bootstrap 卻顯示成功。
#    動任何檔之前先停下（緣起：_global.md 指向已刪除的舊母本，重跑 bootstrap 沒修好也沒報錯）。
DEAD_LINKS=""
if [ ! -e "${PROJECTS_DIR}/_global.md" ] && is_dead_link "${PERSONAL_DIR}/_global.md"; then
  DEAD_LINKS="${DEAD_LINKS}   ${PERSONAL_DIR}/_global.md → $(readlink "${PERSONAL_DIR}/_global.md")\n"
fi
if [ "${ADOPT}" -eq 0 ] && [ ! -e "${PROJ}/PERSONAL.md" ] && is_dead_link "${PERSONAL_DIR}/${PROJECT}.md"; then
  DEAD_LINKS="${DEAD_LINKS}   ${PERSONAL_DIR}/${PROJECT}.md → $(readlink "${PERSONAL_DIR}/${PROJECT}.md")\n"
fi
if [ -n "${DEAD_LINKS}" ]; then
  {
    echo "❌ 預檢失敗（還沒改任何檔）：下列個人層連結指向不存在的檔，照這次的設定不會被修好："
    printf '%b' "${DEAD_LINKS}"
    echo "   這次用的母本目錄＝${PROJECTS_DIR}（來源：${PROJECTS_SRC}；${PROJECTS_STATE}），裡面沒有對應的母本。"
    echo "   常見原因：①PERSONAL_SETTINGS_DIR 沒在這個 shell 生效（在設變數前就開著的終端機或 Claude session 裡跑）②母本搬家了。"
    echo "   處理：在新開的終端機確認 echo \$PERSONAL_SETTINGS_DIR 指向含 _global.md 的目錄後重跑；"
    echo "         或確定不需要母本時，rm 掉上面的連結再重跑（會從範本建真檔）。"
  } >&2
  exit 1
fi

# ── 預檢：疑似漏了 --adopt。範本模式遇到已存在的個人層真檔會原樣保留、畫面顯示成功，卻沒有收進母本目錄。
#    動任何檔之前先停下（緣起：收編專案時少打 --adopt，跑完才發現母本目錄沒有多出該專案）。
if [ "${ADOPT}" -eq 0 ] && [ "${NO_ADOPT}" -eq 0 ] && [ "${TEMPLATE_MODE}" -eq 1 ] \
  && [ -n "${PERSONAL_SETTINGS_DIR:-}" ] \
  && [ -f "${PERSONAL_DIR}/${PROJECT}.md" ] && [ ! -L "${PERSONAL_DIR}/${PROJECT}.md" ]; then
  {
    echo "❌ 預檢停下（還沒改任何檔）：這看起來是要收編，但沒有帶 --adopt。"
    echo "   有設 PERSONAL_SETTINGS_DIR，母本目錄（${PROJECTS_DIR}）裡沒有「${PROJECT}」，本機卻已經有個人層真檔："
    echo "   ${PERSONAL_DIR}/${PROJECT}.md"
    echo "   照這次的參數會走範本模式：那個真檔原樣保留，不會收進母本目錄。"
    echo "   要收編（多數情況）：./bootstrap.sh --adopt ${PROJECT} ${TARGET}"
    echo "   確定只要範本模式、不收編：./bootstrap.sh --no-adopt ${PROJECT} ${TARGET}"
  } >&2
  exit 1
fi

# ── --adopt：建母本（前提已檢查完；到這裡才開始改檔）
if [ "${ADOPT}" -eq 1 ]; then
  mkdir -p "${PROJ}"
  if [ -f "${PERSONAL_DIR}/${PROJECT}.md" ]; then
    cp "${PERSONAL_DIR}/${PROJECT}.md" "${PROJ}/PERSONAL.md"
    echo "📥 收編：${PERSONAL_DIR}/${PROJECT}.md → ${PROJ}/PERSONAL.md（原真檔下面會備份成 .bak-*、換成 symlink）"
  else
    cp "${REPO_DIR}/templates/PERSONAL_PROJECT.template.md" "${PROJ}/PERSONAL.md"
    echo "📄 新建：${PROJ}/PERSONAL.md ← 範本（佈署完到專案打 /setup 填筆記設定）"
  fi
  # 寫成 ~ 開頭，換一台使用者名稱不同的電腦也能用；路徑真的不同再加 deploy-target.<主機短名>
  case "${TARGET}" in
    "${HOME}"/*) TARGET_RECORD="~${TARGET#"${HOME}"}" ;;
    *) TARGET_RECORD="${TARGET}" ;;
  esac
  printf '%s\n' "${TARGET_RECORD}" > "${PROJ}/deploy-target.default"
  echo "📝 寫入：${PROJ}/deploy-target.default＝${TARGET_RECORD}"
fi

mkdir -p "${TARGET}/.claude"
echo "▶ 佈署 ${PROJECT} → ${TARGET}"

# link <symlink 位置> <母本來源>：已正確→跳過；佔位是真檔→備份後換 link（備份在 git 專案裡又沒被忽略→警告）
link() {
  local dst="$1" src="$2"
  if [ ! -e "${src}" ]; then
    echo "⚠️  母本不存在，跳過：${src}"
    return 0
  fi
  if [ -L "${dst}" ] && [ "$(readlink "${dst}")" = "${src}" ]; then
    echo "✅ 已就位：${dst}"
    return 0
  fi
  if [ -e "${dst}" ] || [ -L "${dst}" ]; then
    mv "${dst}" "${dst}.bak-${STAMP}"
    echo "📦 既有檔已備份：${dst}.bak-${STAMP}"
    # 備份留在 git 專案裡又沒被忽略＝會出現在 git status、可能被一起 commit（settings.local.json 的備份可能含機密）。
    # Claude Code 自動加的全域忽略只認原檔名 **/.claude/settings.local.json，不含備份檔名。
    if git -C "$(dirname "${dst}")" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
      && ! git -C "$(dirname "${dst}")" check-ignore -q "${dst}.bak-${STAMP}" 2>/dev/null; then
      echo "⚠️  上面這份備份在 git 專案裡、沒有被 gitignore：確認內容後刪掉，或在該專案的 .gitignore 加一行 *.bak-*"
    fi
  fi
  ln -s "${src}" "${dst}"
  echo "🔗 建立：${dst} → ${src}"
}

# other_kit_root <連結> <相對路徑>：連結指向「另一份本 repo clone 裡的同一個相對路徑」時，印出那份 clone 的根目錄、回傳 0。
# 判斷靠標記檔（bootstrap.sh、user-settings-fragment.json、rules/ 三者都在），不靠資料夾名：
# 別的 skill 庫沒有這三樣，照舊走「只警告、不覆蓋」。生效副本與開發副本分開的做法見 docs/SETUP.md。
other_kit_root() {
  local dst="$1" rel="$2" target root
  [ -L "${dst}" ] || return 1
  target="$(readlink "${dst}")"
  case "${target}" in
    */"${rel}") root="${target%/"${rel}"}" ;;
    *) return 1 ;;
  esac
  [ "${root}" != "${REPO_DIR}" ] || return 1
  [ -f "${root}/bootstrap.sh" ] && [ -f "${root}/user-settings-fragment.json" ] && [ -d "${root}/rules" ] || return 1
  printf '%s' "${root}"
}

# relink_other_kit <目的> <母本> <相對路徑>：同名位置是指向另一份本 repo clone 的連結 → 直接換成指向本 repo、回傳 0；
# 其他情況回傳 1，交給呼叫端照原本的流程處理。不備份：連結本身沒有內容，換掉不會遺失東西；
# 而且備份連結留在 ~/.claude/skills/ 會被 Claude Code 當成另一支 skill 載入。
relink_other_kit() {
  local dst="$1" src="$2" rel="$3" old
  [ -e "${src}" ] || return 1
  old="$(other_kit_root "${dst}" "${rel}")" || return 1
  rm "${dst}"
  ln -s "${src}" "${dst}"
  echo "🔁 改指：${dst} → ${src}（原本指向另一份 clone：${old}）"
}

# copy_if_absent <目的真檔> <範本>：已存在（含 symlink、含死連結）一律不覆蓋
copy_if_absent() {
  local dst="$1" src="$2"
  if [ ! -e "${src}" ]; then
    echo "⚠️  範本不存在，跳過：${src}"
    return 0
  fi
  if [ -e "${dst}" ] || [ -L "${dst}" ]; then
    echo "✅ 已存在（不覆蓋）：${dst}"
    return 0
  fi
  cp "${src}" "${dst}"
  echo "📄 建立：${dst} ← ${src}"
}

# ensure_line <檔> <整行>：冪等追加；檔不存在則建；檔尾無換行先補
ensure_line() {
  local f="$1" line="$2"
  if [ ! -e "${f}" ]; then
    printf '%s\n' "${line}" > "${f}"
    echo "📄 建立：${f}（含 ${line}）"
    return 0
  fi
  if grep -qxF -- "${line}" "${f}"; then
    echo "✅ 已就位：${f} 已含 ${line}"
    return 0
  fi
  if [ -s "${f}" ] && [ -n "$(tail -c1 "${f}")" ]; then
    printf '\n' >> "${f}"
  fi
  printf '%s\n' "${line}" >> "${f}"
  echo "➕ 追加：${line} → ${f}"
}

# 1) 專案 CLAUDE.md（舊模式相容）與 settings 母本（範本模式沒有這兩個，靜默跳過）
if [ "${TEMPLATE_MODE}" -eq 0 ]; then
  if [ -e "${PROJ}/CLAUDE.md" ]; then
    link "${TARGET}/CLAUDE.md" "${PROJ}/CLAUDE.md"
  fi
  link "${TARGET}/.claude/settings.local.json" "${PROJ}/settings.local.json"
fi

# 1-1) 個人層・專案：PERSONAL.md 母本存在→symlink；否則自範本複製（不覆蓋）
mkdir -p "${PERSONAL_DIR}"
if [ -e "${PROJ}/PERSONAL.md" ]; then
  link "${PERSONAL_DIR}/${PROJECT}.md" "${PROJ}/PERSONAL.md"
else
  copy_if_absent "${PERSONAL_DIR}/${PROJECT}.md" "${REPO_DIR}/templates/PERSONAL_PROJECT.template.md"
fi

# 1-2) 個人層・全域：<母本目錄>/_global.md 存在→symlink；否則自範本複製（不覆蓋）
if [ -e "${PROJECTS_DIR}/_global.md" ]; then
  link "${PERSONAL_DIR}/_global.md" "${PROJECTS_DIR}/_global.md"
else
  copy_if_absent "${PERSONAL_DIR}/_global.md" "${REPO_DIR}/templates/PERSONAL_GLOBAL.template.md"
fi

# 1-3) 使用者層 CLAUDE.md 掛全域層（只追加一行、不動其餘內容）
ensure_line "${HOME}/.claude/CLAUDE.md" '@~/.claude/personal/_global.md'

# 2) 通用層 rules：佈署到使用者層（所有專案共用同一份），不放進專案的 .claude/rules
relink_other_kit "${HOME}/.claude/agent-relay-rules" "${REPO_DIR}/rules" "rules" \
  || link "${HOME}/.claude/agent-relay-rules" "${REPO_DIR}/rules"

# 2-0) 移除舊版佈署留下的 <目標>/.claude/rules 連結——只動「指向本 repo rules/ 的 symlink」；
#      專案自己的 .claude/rules（真資料夾、或指向別處的連結）是專案的東西，不碰
OLD_RULES="${TARGET}/.claude/rules"
if [ -L "${OLD_RULES}" ] && [ "$(readlink "${OLD_RULES}")" = "${REPO_DIR}/rules" ]; then
  rm "${OLD_RULES}"
  echo "🧹 移除舊版連結：${OLD_RULES}（規則檔改由 ~/.claude/agent-relay-rules 提供）"
elif [ -L "${OLD_RULES}" ] && ! [ -e "${OLD_RULES}" ]; then
  echo "⚠️  ${OLD_RULES} 是死連結（指向 $(readlink "${OLD_RULES}")），可能是 repo 搬家或改名前的舊佈署；確認不是專案自己的東西後可 rm 掉"
fi

# 2-1) 使用者層 skills（~/.claude/skills/，跨專案、所有 worktree 都吃得到）
if [ -d "${REPO_DIR}/skills" ]; then
  mkdir -p "${HOME}/.claude/skills"
  for src in "${REPO_DIR}/skills"/*/; do
    [ -d "${src}" ] || continue
    src="${src%/}"
    dst="${HOME}/.claude/skills/$(basename "${src}")"
    # 同名位置是指向另一份本 repo clone 的連結（例：生效副本與開發副本之間切換）→ 直接改指
    if relink_other_kit "${dst}" "${src}" "skills/$(basename "${src}")"; then
      continue
    fi
    # 同名位置已是「指向別處、而且目標還在」的連結＝別的 skill 庫佈署的同名 skill：只警告、不備份覆蓋
    # （覆蓋會讓對方的 skill 靜默消失）。目標已不存在的死連結照 link() 備份後換掉。
    if [ -L "${dst}" ] && [ -e "${dst}" ] && [ "$(readlink "${dst}")" != "${src}" ]; then
      echo "⚠️  ${dst} 已指向別處（$(readlink "${dst}")），未覆蓋。要改用本 repo 的版本：確認那份不再需要後 rm 這個連結，再重跑本腳本"
      continue
    fi
    # 同名位置是真資料夾＝使用者自己放的 skill：備份成 <名>.bak-* 會留在 skills/ 裡，被 Claude Code
    # 以資料夾名載入成另一支 skill（實測），所以不備份、不建連結，只警告。
    if [ -d "${dst}" ] && [ ! -L "${dst}" ]; then
      echo "⚠️  ${dst} 是真資料夾（不是本 repo 的連結），未覆蓋。要改用本 repo 的版本：把它移到 ~/.claude/skills/ 以外的地方，再重跑本腳本"
      continue
    fi
    link "${dst}" "${src}"
  done
fi

# 2-2) 使用者層 agents（~/.claude/agents/）——逐檔連結，讓該夾能同時容納非本 repo 管理的 agent
if [ -d "${REPO_DIR}/agents" ]; then
  mkdir -p "${HOME}/.claude/agents"
  for src in "${REPO_DIR}/agents"/*.md; do
    [ -e "${src}" ] || continue
    relink_other_kit "${HOME}/.claude/agents/$(basename "${src}")" "${src}" "agents/$(basename "${src}")" \
      || link "${HOME}/.claude/agents/$(basename "${src}")" "${src}"
  done
fi

# 2-3) 使用者層 hooks 入口（~/.claude/agent-relay-hooks → 本 repo hooks/）——settings 只寫這個固定入口，
#      不寫 repo 實際路徑（換一台 repo 路徑不同的機器，寫死本機絕對路徑的 hook 會全數失效）
USER_SETTINGS="${HOME}/.claude/settings.json"
if [ -d "${REPO_DIR}/hooks" ]; then
  relink_other_kit "${HOME}/.claude/agent-relay-hooks" "${REPO_DIR}/hooks" "hooks" \
    || link "${HOME}/.claude/agent-relay-hooks" "${REPO_DIR}/hooks"
  # 舊入口 workflow-hooks：settings 還在用就保留（先拆會讓所有 hook 失效），不再用了才移除
  OLD_HOOKS="${HOME}/.claude/workflow-hooks"
  if [ -L "${OLD_HOOKS}" ] && [ "$(readlink "${OLD_HOOKS}")" = "${REPO_DIR}/hooks" ]; then
    if [ -f "${USER_SETTINGS}" ] && grep -q 'workflow-hooks/' "${USER_SETTINGS}"; then
      echo "ℹ️  舊入口 ${OLD_HOOKS} 先保留：${USER_SETTINGS} 還在用它。照下方第 1 步把 hook 指令改成 agent-relay-hooks 後重跑本腳本，就會移除"
    else
      rm "${OLD_HOOKS}"
      echo "🧹 移除舊入口：${OLD_HOOKS}（settings 已不再使用）"
    fi
  fi
fi

# 3) project-rules：專案層頂層所有 *.md（CLAUDE.md／PERSONAL.md 除外）逐檔連結；範本模式無此層
if [ "${TEMPLATE_MODE}" -eq 0 ]; then
  if [ -L "${TARGET}/.claude/project-rules" ]; then
    mv "${TARGET}/.claude/project-rules" "${TARGET}/.claude/project-rules.bak-${STAMP}"
    echo "📦 舊版整夾 symlink 已備份：${TARGET}/.claude/project-rules.bak-${STAMP}"
  fi
  mkdir -p "${TARGET}/.claude/project-rules"
  for src in "${PROJ}"/*.md; do
    [ -e "${src}" ] || continue
    base="$(basename "${src}")"
    [ "${base}" = "CLAUDE.md" ] && continue
    [ "${base}" = "PERSONAL.md" ] && continue   # 個人層走 1-1)
    link "${TARGET}/.claude/project-rules/${base}" "${src}"
  done
fi

# 4) worktree 的 settings 複本也接回母本（claude --worktree 生成的快照只含 MCP 設定）
if [ -d "${TARGET}/.claude/worktrees" ] && [ -e "${PROJ}/settings.local.json" ]; then
  for d in "${TARGET}/.claude/worktrees"/*/; do
    [ -d "${d}" ] || continue
    mkdir -p "${d}.claude"
    link "${d}.claude/settings.local.json" "${PROJ}/settings.local.json"
  done
fi

# 5) gitignore 檢查（只警告、不代改）——個人層 settings 不得入專案版控
if git -C "${TARGET}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if ! git -C "${TARGET}" check-ignore -q ".claude/settings.local.json" 2>/dev/null; then
    echo "⚠️  .claude/settings.local.json 未被 gitignore——請確認專案 .gitignore（個人設定不入專案版控）"
  fi
fi

# 5-1) 死連結清單（只列、不刪）：本 repo 刪掉或改名 skill／agent 後，舊連結會留在使用者層
DEAD_REPO_LINKS=""
for l in "${HOME}/.claude/skills"/* "${HOME}/.claude/agents"/* "${HOME}/.claude/personal"/* \
         "${HOME}/.claude/agent-relay-rules" "${HOME}/.claude/agent-relay-hooks"; do
  [ -L "${l}" ] || continue
  [ -e "${l}" ] && continue
  case "$(readlink "${l}")" in
    "${REPO_DIR}"/*|"${PROJECTS_DIR}"/*) DEAD_REPO_LINKS="${DEAD_REPO_LINKS}   ${l} → $(readlink "${l}")\n" ;;
  esac
done
if [ -n "${DEAD_REPO_LINKS}" ]; then
  echo "⚠️  下列連結指向本 repo 或母本目錄裡已不存在的檔（多半是改名或刪除後的殘留），確認後可 rm 掉："
  printf '%b' "${DEAD_REPO_LINKS}"
fi

# 6) 使用者層 settings 檢查（只警告、不代改）——沒合併片段時 hooks 不會跑、讀規則檔每次都跳權限詢問
REPO_NAME="$(basename "${REPO_DIR}")"
FRAGMENT="${REPO_DIR}/user-settings-fragment.json"
# 可貼上的合併指令：本腳本不寫 settings.json，只印指令讓使用者看過再貼。先備份、結果寫暫存檔、確認是合法 JSON 才覆蓋。
# 合併規則住 tools/merge-user-settings.jq（跟上面的缺項比對同一套：資料夾名替換、hooks 以「事件＋command」比對）。
MERGE_JQ="jq --arg repo '${REPO_NAME}' --slurpfile frag '${FRAGMENT}' -f '${REPO_DIR}/tools/merge-user-settings.jq'"
MERGE_TAIL="> '${USER_SETTINGS}.tmp' && jq -e . '${USER_SETTINGS}.tmp' >/dev/null && mv '${USER_SETTINGS}.tmp' '${USER_SETTINGS}' && echo '✅ 已合併，重跑 bootstrap 確認、再開新 session'"
if [ ! -f "${USER_SETTINGS}" ]; then
  echo "⚠️  ${USER_SETTINGS} 不存在：hooks 與 Read 允許規則都還沒生效。要用片段建立，複製下面這一行貼到終端機（需要 jq）："
  echo "   mkdir -p '$(dirname "${USER_SETTINGS}")' && echo '{}' | ${MERGE_JQ} ${MERGE_TAIL}"
else
  if command -v jq >/dev/null 2>&1 && [ -f "${FRAGMENT}" ] && jq -e . "${USER_SETTINGS}" >/dev/null 2>&1; then
    # 逐項比對片段的三個鍵：permissions.allow／ask 比整條字串；hooks 比「事件＋command」（matcher 不比）。
    # 片段 allow 裡的 /agent-relay-kit/ 先換成本 repo 實際資料夾名再比（clone 成別的名字時，該合併的是改過的那條）。
    SETTINGS_MISSING="$(jq -r --arg repo "${REPO_NAME}" --slurpfile frag "${FRAGMENT}" '
      . as $s | $frag[0] as $f
      | ( ($f.permissions.allow // [])[] | gsub("/agent-relay-kit/"; "/" + $repo + "/")
          | select(. as $e | ($s.permissions.allow // []) | any(. == $e) | not)
          | "   permissions.allow：" + . ),
        ( ($f.permissions.ask // [])[]
          | select(. as $e | ($s.permissions.ask // []) | any(. == $e) | not)
          | "   permissions.ask：" + . ),
        ( ($f.hooks // {}) | to_entries[] | .key as $ev
          | .value[]?.hooks[]?.command
          | select(. as $c | [($s.hooks[$ev] // [])[]?.hooks[]?.command] | any(. == $c) | not)
          | "   hooks.\($ev)：" + . )
    ' "${USER_SETTINGS}" 2>/dev/null)" || SETTINGS_MISSING="   （jq 比對失敗，請手動對照 ${FRAGMENT}）"
    if [ -n "${SETTINGS_MISSING}" ]; then
      echo "⚠️  ${USER_SETTINGS} 還沒合併 user-settings-fragment.json 的下列項目（照下方第 1 步合併；hooks 沒合併就不會跑，Read 規則沒合併每次讀規則檔都會跳權限詢問）："
      printf '%s\n' "${SETTINGS_MISSING}"
      echo "   要一次補齊，複製下面這一行貼到終端機（先備份成 settings.json.bak-<時間>；既有設定保留，只補缺的，重複貼不會加出重複項）："
      echo "   cp '${USER_SETTINGS}' '${USER_SETTINGS}.bak-'\"\$(date +%Y%m%d%H%M%S)\" && ${MERGE_JQ} '${USER_SETTINGS}' ${MERGE_TAIL}"
    else
      echo "✅ ${USER_SETTINGS} 已包含 user-settings-fragment.json 的三個鍵（permissions.allow、permissions.ask、hooks）"
    fi
  else
    # 沒有 jq、或 settings 不是合法 JSON：退回只認關鍵字的粗檢查
    if command -v jq >/dev/null 2>&1 && ! jq -e . "${USER_SETTINGS}" >/dev/null 2>&1; then
      echo "⚠️  ${USER_SETTINGS} 不是合法 JSON（jq 讀不了）：Claude Code 也可能讀不了，先修好再重跑本腳本"
    fi
    grep -q 'agent-relay-hooks/' "${USER_SETTINGS}" \
      || echo "⚠️  ${USER_SETTINGS} 的 hooks 沒有走 \$HOME/.claude/agent-relay-hooks/ 入口：照下方第 1 步合併 hooks"
    grep -q 'Read(~/.claude/agent-relay-rules/\*\*)' "${USER_SETTINGS}" \
      || echo "⚠️  ${USER_SETTINGS} 缺少 Read 允許規則：模型每次讀規則檔都會跳權限詢問，照下方第 1 步合併 permissions.allow"
  fi
  echo "ℹ️  上面只比對本 repo 的 user-settings-fragment.json；你若另有其他來源的設定片段（例：個人層母本目錄或其他工具包提供的），要自己核對有沒有合併"
  if [ "${REPO_NAME}" != "agent-relay-kit" ]; then
    echo "⚠️  本 repo 資料夾叫「${REPO_NAME}」不是 agent-relay-kit：片段裡的 Read(//**/agent-relay-kit/…) 兩條要改成 Read(//**/${REPO_NAME}/…)"
  fi
  if grep -q 'agent-relay-kit/rules/\*\*' "${USER_SETTINGS}" && grep -q 'claudeMdExcludes' "${USER_SETTINGS}"; then
    echo "ℹ️  ${USER_SETTINGS} 的 claudeMdExcludes 裡 agent-relay-kit/rules 那條已用不到（rules 不再放進專案），可以刪掉"
  fi
fi

echo ""
echo "完成。接下來（見 docs/SETUP.md）："
echo "  0. 到專案目錄開 Claude Code 打 /setup（首次：填語言／筆記 profile／筆記位置；已設定過不重問，缺的筆記目錄或 HANDOFF 會補建）"
echo "  1. 使用者層設定：把 ${REPO_DIR}/user-settings-fragment.json 的三項（permissions.ask、permissions.allow、hooks）合併進 ~/.claude/settings.json（內容見片段 _comment：permissions 攔截＋讀規則檔免詢問＋Bash 指令守門／HANDOFF／需求卡／密鑰掃描 hooks；hook 路徑已是 \$HOME/.claude/agent-relay-hooks/…，不用改）；上方印了合併指令就直接貼那一行"
if [ "${ADOPT}" -eq 1 ]; then
  echo "  ⬆️ 收編的檔在 ${PROJ}/：到個人層母本 repo commit＋push；其他電腦 pull 後跑 ./bootstrap.sh ${PROJECT}（專案路徑不同就先加 deploy-target.<主機短名>）"
fi
if [ "${TEMPLATE_MODE}" -eq 0 ]; then
  echo "  2. skills：專案自己的 SKILL.md 隨專案 repo clone 自動到位，不用另外佈署"
  echo "  3. memory 指標（可跳過）：見 ${PROJ}/MEMORY_REBUILD.md（若存在）"
fi
