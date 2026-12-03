#!/bin/bash
# bash-guard.sh — Bash 指令守門 hook（全域，掛 ~/.claude/settings.json 的 PreToolUse，matcher Bash）。
#
# 用途：比對 stdin JSON 的 tool_input.command，命中下列任一條就 exit 2 擋下（stderr 回饋給模型）：
#   1. 裸呼叫 python／python3（rules/LOCAL_TOOLBOX.md §2 Python 條）：只比對「指令起始位置」的 token，
#      grep 內容、檔名含 python 不誤傷。正則沿用舊 inline hook，未擴大。
#   2. sed 就地改檔（-i／-i.bak／-ni／--in-place，含 gsed）（§2「禁止的改檔方式」）。
#   3. perl 就地改檔（-i／-pi／-i.bak 等）（同上）。
#   2、3 的「指令位置」：行首、| ; & ` ( $( 之後、xargs 之後、find -exec 之後、bash -c "…" 引號內；
#   允許前綴 env／command／exec／sudo／nice 與絕對路徑（/usr/bin/sed）。
# 已知誤擋：引號內含 | 再接 sed -i（如 grep -E 'a|sed -i'）、heredoc 某行以 sed -i 開頭、
#   sed 腳本內容含「空白-i」。被擋時改寫指令即可（例：grep -F 'sed -i'）。
# 已知漏擋：把指令寫進腳本檔再執行、eval、變數展開組出的指令。第一道防線仍是 LOCAL_TOOLBOX 禁令本身。
# 依賴 jq；jq 不在或 stdin 空＝放行（exit 0），不因 hook 壞掉卡住所有 Bash 指令。bash 3.2 相容。

command -v jq >/dev/null 2>&1 || exit 0
input="$(cat)"
[ -n "${input}" ] || exit 0
cmd="$(printf '%s' "${input}" | jq -r '.tool_input.command // ""' 2>/dev/null)" || exit 0
[ -n "${cmd}" ] || exit 0

# 指令位置前綴（sed／perl 共用）
pos='(^|[|;&`(]|\$\(|xargs[[:space:]]+([^|;&]*[[:space:]])?|-exec[[:space:]]+|-c[[:space:]]+["'"'"'])[[:space:]]*((env|command|exec|sudo|nice)[[:space:]]+)*([^[:space:]|;&]*/)?'

re_python='(^|\||;|&|`|\$\()[[:space:]]*python3?([[:space:]]|$)'
re_sed="${pos}g?sed[[:space:]]+([^|;&]*[[:space:]])?(-[a-zA-Z]*i|--in-place)"
# perl 開關可叢集（-pi、-lpi、-0777 -pi）；只認可接在 i 前面的無參數開關，避免 -Mstrict 這類誤中
re_perl="${pos}perl[[:space:]]+([^|;&]*[[:space:]])?-[pnlaws0-9]*i"

if printf '%s' "${cmd}" | grep -Eq "${re_python}"; then
  echo '🚫 禁止裸呼叫 python/python3（rules/LOCAL_TOOLBOX.md §2）：臨時 JSON 解析改用 jq；要跑 Python 一律 uv run／uvx。' >&2
  exit 2
fi
if printf '%s' "${cmd}" | grep -Eq "${re_sed}"; then
  echo '🚫 禁止 sed -i 改檔（rules/LOCAL_TOOLBOX.md §2 禁止的改檔方式）：單檔用 Edit／Write；批次替換用 sd（先 -p 預覽）；YAML／JSON 用 yq -i／jq。只是要讀檔請用 sed -n（不加 -i）。' >&2
  exit 2
fi
if printf '%s' "${cmd}" | grep -Eq "${re_perl}"; then
  echo '🚫 禁止 perl -i 改檔（rules/LOCAL_TOOLBOX.md §2 禁止的改檔方式）：單檔用 Edit／Write；批次替換用 sd（先 -p 預覽）；YAML／JSON 用 yq -i／jq。' >&2
  exit 2
fi
exit 0
