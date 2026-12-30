#!/bin/bash
# machine-paths.sh — 本機設定檔 agent-relay-kit.local 的唯一讀寫入口（hook 與 skill 共用，解析規則只住這裡）。
#
# 本機設定檔放什麼、為什麼不進版控：templates/agent-relay-kit.local.template 檔頭。
# 位置：本腳本所在的 agent-relay-kit（實際在跑的那一份）的上一層，檔名固定 agent-relay-kit.local。
#   位置由本腳本的實體路徑往上算（cd -P 會穿過 symlink），不經過 ~/.claude/。
#
# 用法：
#   machine-paths.sh path                 印本機設定檔的絕對路徑（檔案不存在也印）
#   machine-paths.sh get <鍵>             印值（~/ 開頭會展開成家目錄）；沒有這個鍵或檔案不存在＝exit 1、不印
#   machine-paths.sh set <鍵> <值>        寫入（檔案不存在先從模板建；同鍵已存在就換掉），印「已寫入 …」
#   machine-paths.sh list                 印所有合法的「鍵=值」行
# 允許的鍵（跟模板的清單一致；tests/run-hook-tests.sh 會比對兩邊）：
#   notes_dir.<專案名>、repo_dir.<專案名>、personal_dir
# 值：絕對路徑或 ~/ 開頭；不接受換行。
# 結束碼：0＝成功；1＝找不到（檔案或鍵）；2＝用法錯、鍵不在允許清單、值格式不對、寫入失敗。
# 測試用：AGENT_RELAY_TEST_MODE=1 且 AGENT_RELAY_LOCAL_FILE=<路徑> 才改用該路徑（兩個都要設，避免殘留變數誤用）。
# bash 3.2 相容；只用 awk、mv、cp，不用 sed -i。

set -uo pipefail

HERE="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)" || exit 2
KIT="$(cd -P "${HERE}/.." && pwd)" || exit 2
TEMPLATE="${KIT}/templates/agent-relay-kit.local.template"
if [ "${AGENT_RELAY_TEST_MODE:-}" = "1" ] && [ -n "${AGENT_RELAY_LOCAL_FILE:-}" ]; then
  LOCAL_FILE="${AGENT_RELAY_LOCAL_FILE}"
else
  LOCAL_FILE="$(dirname "${KIT}")/agent-relay-kit.local"
fi

die() { printf 'machine-paths.sh：%s\n' "$*" >&2; exit 2; }

valid_key() {
  case "$1" in
    personal_dir) return 0 ;;
    notes_dir.*|repo_dir.*)
      local name="${1#*.}"
      [ -n "${name}" ] || return 1
      case "${name}" in *[!A-Za-z0-9._-]*) return 1 ;; esac
      return 0 ;;
    *) return 1 ;;
  esac
}

# 印檔內所有合法行（鍵在允許清單、值非空）；同鍵出現多次只留第一筆
valid_lines() {
  [ -f "${LOCAL_FILE}" ] || return 0
  local line key
  while IFS= read -r line || [ -n "${line}" ]; do
    case "${line}" in ''|\#*) continue ;; esac
    case "${line}" in *=*) ;; *) continue ;; esac
    key="${line%%=*}"
    valid_key "${key}" || continue
    [ -n "${line#*=}" ] || continue
    printf '%s\n' "${line}"
  done < "${LOCAL_FILE}" | awk -F= '!seen[$1]++'
}

cmd="${1:-}"
case "${cmd}" in
  path)
    printf '%s\n' "${LOCAL_FILE}" ;;
  get)
    [ $# -eq 2 ] || die "用法：get <鍵>"
    valid_key "$2" || die "鍵不在允許清單：$2"
    val="$(valid_lines | awk -F= -v k="$2" '$1 == k { sub(/^[^=]*=/, ""); print; exit }')"
    [ -n "${val}" ] || exit 1
    case "${val}" in \~/*) val="${HOME}/${val#\~/}" ;; esac
    printf '%s\n' "${val}" ;;
  set)
    [ $# -eq 3 ] || die "用法：set <鍵> <值>"
    valid_key "$2" || die "鍵不在允許清單：$2"
    case "$3" in /*|\~/*) ;; *) die "值要是絕對路徑或 ~/ 開頭：$3" ;; esac
    case "$3" in *$'\n'*) die "值不能有換行" ;; esac
    if [ ! -f "${LOCAL_FILE}" ]; then
      [ -f "${TEMPLATE}" ] || die "找不到模板：${TEMPLATE}"
      cp "${TEMPLATE}" "${LOCAL_FILE}" || die "建不了 ${LOCAL_FILE}"
    fi
    tmp="${LOCAL_FILE}.tmp.$$"
    awk -v k="$2" -v v="$3" '
      BEGIN { done = 0 }
      index($0, k "=") == 1 { if (!done) { print k "=" v; done = 1 }; next }
      { print }
      END { if (!done) print k "=" v }
    ' "${LOCAL_FILE}" > "${tmp}" && mv "${tmp}" "${LOCAL_FILE}" || { rm -f "${tmp}"; die "寫不進 ${LOCAL_FILE}"; }
    printf '已寫入 %s：%s=%s\n' "${LOCAL_FILE}" "$2" "$3" ;;
  list)
    valid_lines ;;
  *)
    die "用法：path｜get <鍵>｜set <鍵> <值>｜list" ;;
esac
