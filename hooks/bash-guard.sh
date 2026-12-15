#!/bin/bash
# bash-guard.sh — Bash 指令守門 hook（全域，掛 ~/.claude/settings.json 的 PreToolUse，matcher Bash）。
#
# 用途：比對 stdin JSON 的 tool_input.command，命中下列任一條就 exit 2 擋下（stderr 回饋給模型）：
#   1. 裸呼叫 python／python3（含 python3.12 這類版本尾碼）（rules/LOCAL_TOOLBOX.md §2 Python 條）。
#   2. sed 就地改檔（-i／-i.bak／-ibak／-i~／-ni／-I／--in-place，含 gsed）（§2「禁止的改檔方式」）。
#   3. perl 就地改檔（-i／-pi／-i.bak 等）（同上）。
#   4. git force push（-f、--force、--force-with-lease、--mirror、+refspec 含加引號）：個人層範本「Git 操作權限」
#      列為絕對禁止，只寫成文字攔不住，這裡做機械攔截。
#   「指令位置」：行首、| ; & ` ( { $( 之後、xargs 之後、find -exec 之後、bash -c／bash -lc 等 sh 系 "…" 引號內；
#   之後可接任意個前綴：then／do／else／time／! ／{ ／( ／env／command／exec／sudo（含 -u 使用者等開關）／
#   nice／nohup／timeout <秒數>／VAR=值；前綴與指令都可帶絕對路徑（/usr/bin/env、/usr/bin/sed）。
# 放行（不算誤擋）：grep／rg 樣式裡的 \|（前面是反斜線的 | 不當分隔）；引號結束標記的 heredoc 內容（比對前先拿掉，見下方 scan）。
# 已知誤擋：引號內含 | ; & 再接被擋的指令（如 git commit -m "a; sed -i b"）、沒加引號的 heredoc 某行以被擋指令開頭、
#   sed 腳本內容含「空白-i空白」（如 sed -E 's/ -i / /'）、sed 參數裡以 -i 開頭的檔名（與 -ibak 無法區分）。被擋時改寫指令即可（例：grep -F、改用 Write 建檔）。
# 已知漏擋：寫進腳本檔再執行、eval、變數展開組出的指令；ruby -pi、awk -i inplace 不在禁令範圍。
#   第一道防線仍是禁令本身。
# 回歸測試：tests/bash-guard-cases.tsv＋tests/run-bash-guard-tests.sh（CI 會跑）；改正則先加案例再改。
# 依賴 jq；jq 不在或 stdin 空＝放行（exit 0），不因 hook 壞掉卡住所有 Bash 指令。bash 3.2 相容。
#   語法錯誤除外：bash 以 exit 2 結束＝擋下所有 Bash 指令。改本檔前先讀 rules/KNOWN_ISSUES.md §4「hook 腳本有語法錯誤」。

command -v jq >/dev/null 2>&1 || exit 0
input="$(cat)"
[ -n "${input}" ] || exit 0
cmd="$(printf '%s' "${input}" | jq -r '.tool_input.command // ""' 2>/dev/null)" || exit 0
[ -n "${cmd}" ] || exit 0

# 比對前先拿掉「引號結束標記的 heredoc」內容（<<'EOF'、<<"EOF"、<<\EOF、<<-'EOF'）：shell 不展開也不執行它，
#   裡面寫的反引號、指令字樣都是純文字（例：PR 說明、筆記內容）。不拿掉的情況：
#   沒加引號的 heredoc（反引號與 $( ) 會執行）；開頭那一行出現 sh／bash／zsh／eval／source（內容會被當指令跑）。
#   結束標記那一行也拿掉；heredoc 結束之後的指令照常比對。
q="'"
scan="$(printf '%s\n' "${cmd}" | awk -v q="${q}" '
  skip { t = $0; if (dash) sub(/^\t+/, "", t); if (t == delim) skip = 0; next }
  { print }
  match($0, "<<-?[ \t]*(" q "[^" q "]+" q "|\"[^\"]+\"|\\\\[A-Za-z_][A-Za-z0-9_]*)") {
    if ($0 ~ /(^|[^A-Za-z0-9_.-])((ba|z|da|k)?sh|eval|source)([ \t]|$)/) next
    op = substr($0, RSTART, RLENGTH)
    dash = (op ~ /^<<-/)
    d = op; sub(/^<<-?[ \t]*/, "", d); gsub("[" q "\"\\\\]", "", d)
    delim = d; skip = 1
  }')" || scan="${cmd}"
[ -n "${scan}" ] || scan="${cmd}"

# 指令位置：分隔符號之後，再接任意個前綴字，最後可帶路徑
# shell 的 -c 可和其他開關叢集（bash -lc、sh -ec），只認 sh 系直譯器，避免 grep -c "…" 這類誤中
# 管線 | 前面是反斜線（\|）時不算分隔：那是 grep／rg 樣式裡跳脫過的字面字元，不是管線
sep='(^|(^|[^\\])\||[;&`({]|\$\(|xargs[[:space:]]+([^|;&]*[[:space:]])?|-exec[[:space:]]+|-c[[:space:]]+["'"'"']|(ba|z|da|k)?sh[[:space:]]+(-[a-zA-Z]+[[:space:]]+)*-[a-zA-Z]*c[a-zA-Z]*[[:space:]]+["'"'"'])'
# 前綴可帶路徑（/usr/bin/env）；sudo 可帶開關與開關參數（sudo -u me、sudo -E）
prefix='(then|do|else|time|!|\{|\(|([^[:space:]|;&]*/)?(env|command|exec|nice|nohup)|([^[:space:]|;&]*/)?sudo([[:space:]]+-[a-zA-Z]+([[:space:]]+[^-[:space:]|;&][^[:space:]|;&]*)?)*|timeout[[:space:]]+[0-9.]+[smhd]?|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]|;&]*)'
pos="${sep}[[:space:]]*(${prefix}[[:space:]]+)*([^[:space:]|;&]*/)?"
# 參數區：不跨越指令分隔，也不跨進 $( … ) 子指令（避免 sed -n 5p "$(rg -li x)" 誤中）
args='([^|;&($]*[[:space:]])?'
# 開關結尾：後面接空白、. 、引號或行尾（避免 -index 這類長參數誤中）
endflag="([[:space:].'\"]|\$)"

re_python="${pos}python(3(\\.[0-9]+)?)?([[:space:]]|\$)"
# GNU sed 的 -i 可直接黏備份尾碼（-ibak、-i~、-i_old），所以 -i 後面接任何非空白字元都算
re_sed="${pos}g?sed[[:space:]]+${args}(-[a-zA-Z]*[iI]([^[:space:]]*)${endflag}|--in-place)"
# perl 開關可叢集（-pi、-lpi、-0777 -pi）；只認可接在 i 前面的無參數開關，避免 -Mstrict 這類誤中
re_perl="${pos}perl[[:space:]]+${args}-[pnlaws0-9]*i${endflag}"
# git 與 push 之間只允許全域選項（-C 路徑、-c k=v、--no-pager…），避免 commit 訊息裡的「git push -f」誤中
git_opts='((-C|-c)[[:space:]]+[^[:space:]]+[[:space:]]+|--?[a-zA-Z][a-zA-Z-]*(=[^[:space:]]*)?[[:space:]]+)*'
re_force="${pos}git[[:space:]]+${git_opts}push([[:space:]]+[^|;&]*)?[[:space:]](-[a-zA-Z]*f[a-zA-Z]*|--force|--force-with-lease(=[^[:space:]]*)?|--force-if-includes|--mirror|[\"']?\\+[^[:space:]]+)([[:space:]]|\$)"

if printf '%s' "${scan}" | grep -Eq "${re_python}"; then
  echo '🚫 禁止裸呼叫 python/python3（rules/LOCAL_TOOLBOX.md §2）：臨時 JSON 解析改用 jq；要跑 Python 一律 uv run／uvx。' >&2
  exit 2
fi
if printf '%s' "${scan}" | grep -Eq "${re_sed}"; then
  echo '🚫 禁止 sed -i 改檔（rules/LOCAL_TOOLBOX.md §2 禁止的改檔方式）：單檔用 Edit／Write；批次替換用 sd（先 -p 預覽）；YAML／JSON 用 yq -i／jq。只是要讀檔請用 sed -n（不加 -i）。' >&2
  exit 2
fi
if printf '%s' "${scan}" | grep -Eq "${re_perl}"; then
  echo '🚫 禁止 perl -i 改檔（rules/LOCAL_TOOLBOX.md §2 禁止的改檔方式）：單檔用 Edit／Write；批次替換用 sd（先 -p 預覽）；YAML／JSON 用 yq -i／jq。' >&2
  exit 2
fi
if printf '%s' "${scan}" | grep -Eq "${re_force}"; then
  echo '🚫 禁止 git force push（-f／--force／--force-with-lease／+refspec；個人層「Git 操作權限」列為絕對禁止）：遠端分支歷史被改寫無法自行復原。要改已 push 的 commit，請停下來問使用者。' >&2
  exit 2
fi
exit 0
