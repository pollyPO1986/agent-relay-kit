# merge-user-settings.jq — 把 user-settings-fragment.json 合併進使用者層 settings（bootstrap.sh 結尾印出的合併指令用）
# 用法：jq --arg repo <本 repo 資料夾名> --slurpfile frag <片段路徑> -f merge-user-settings.jq <settings.json>
#   settings.json 還不存在時，輸入給 {}（echo '{}' | jq … -f merge-user-settings.jq）。
# 規則（跟 bootstrap.sh 的缺項比對同一套，合併完重跑 bootstrap 會印 ✅）：
#   permissions.allow／ask：取聯集，既有的保留原順序，片段裡沒有的才加在後面；allow 的 /agent-relay-kit/ 換成 $repo。
#   hooks：以「事件＋command」比對；片段某一組裡有 command 還沒掛，就把那一組（只留缺的 command）加到該事件後面。
#   片段的 _comment 不合併；settings 其他鍵一律不動。重複執行結果不變。
def addall($xs): reduce $xs[] as $x (.; if any(.[]; . == $x) then . else . + [$x] end);
$frag[0] as $f
| .permissions.allow = ((.permissions.allow // []) | addall([($f.permissions.allow // [])[] | gsub("/agent-relay-kit/"; "/" + $repo + "/")]))
| .permissions.ask = ((.permissions.ask // []) | addall($f.permissions.ask // []))
| reduce (($f.hooks // {}) | to_entries[]) as $e (.;
    [(.hooks[$e.key] // [])[]?.hooks[]?.command] as $have
    | reduce $e.value[] as $g (.;
        [$g.hooks[] | select(.command as $c | $have | any(. == $c) | not)] as $miss
        | if ($miss | length) > 0 then .hooks[$e.key] = ((.hooks[$e.key] // []) + [$g + {hooks: $miss}]) else . end))
