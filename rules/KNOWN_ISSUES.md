# KNOWN_ISSUES — 已知限制與踩坑紀錄（harness／工具層）

> **這份檔案是什麼**：Claude
> Code 這個工具本身的已知限制、與我們實測踩過的坑。動 settings／hooks／worktree／symlink 之前先掃一眼，別重走前人的冤枉路。新增條目屬 🟢 可自行改（見 MAINTENANCE_AND_LETTER
> §一）；一個坑一條、附證據（出處、版本號）；日期只寫在檔尾變更紀錄（`CODING_STYLE.md` §6-1）。

## 1. 設定（settings）相關

- **改設定 → 重啟 session 才算數。** 設定在 session 開場載入；中途改
  `settings.json`／`settings.local.json`（尤其把檔案換成 symlink、inode 變了）熱載入不可靠，`/hooks`
  選單重載也不保證生效。**驗證任何設定變更的唯一可靠方式＝開全新 session**（實測：兩個 session 都中招）。
- **`claude --worktree`
  生成的 settings 快照只含 MCP 設定**，不含 hooks／permissions（實測 93
  bytes）。所以：需要「到處都生效」的設定一律放**使用者層
  `~/.claude/settings.json`**；專案層只放 allow 清單與 MCP。bootstrap.sh 會把 worktree 快照接回母本 symlink（維持單源，非必需保險）。
- **`permissions.ask` 會拆開複合指令逐段比對，但比的是指令文字，換個寫法就漏。** 本條是 ask 攔截行為的全文，其他檔只寫指標。
  - 機制（官方 permissions 文件）：ask／deny 規則遇到 `&&`、`||`、`;`、`|`、`&`、換行會拆段，任一段符合就攔；同一頁也寫明規則比對的是指令文字、不是安全邊界（官方例：`Bash(git push *)` 擋不住 `git -C . push`）。
  - 實測（Claude Code 2.1.337，自動模式，拋棄式 repo，有沒有跳詢問由使用者看畫面確認）：

    | 指令 | 規則 | 跳詢問？ |
    | --- | --- | --- |
    | `git commit --dry-run` | `Bash(git commit *)` | ✅ 跳 |
    | `cd <repo> && git add x && git commit -m t` | 同上 | ✅ 跳 |
    | `cd <repo>; git add x; git commit -m t` | 同上 | ✅ 跳 |
    | `git -C <repo> commit -m t` | 同上 | ❌ 沒跳（不以 `git commit` 開頭） |
    | `git merge -h`、`cd <repo> && git merge -h` | `Bash(git merge *)` | ✅ 都跳 |
    | `git reset --hard -h`、`cd <repo> && git reset --hard`、`cd <repo> && git reset --hard HEAD` | `Bash(git reset --hard)`、`Bash(git reset --hard *)` | ✅ 都跳 |
    | `gh pr merge --help`、`cd <repo> && gh pr merge --help` | `Bash(gh pr merge *)` | ✅ 都跳 |
    | `GH_CONFIG_DIR=<路徑> gh pr merge --help`（環境變數前綴） | 同上 | ✅ 跳 |
    | `git -C <repo> reset --hard -h` | 無規則符合 | ⚠️ 跳了，但推測是自動模式自己判斷 `reset --hard` 有風險，不是規則攔到：同樣的 `git -C` 寫法在 `commit` 沒跳。一般模式下未測，**不要當成攔得到** |

  - 所以：①ask 擋得住「照常寫法」的誤觸，包括複合指令與環境變數前綴 ②擋不住換了寫法的同一動作：把 git 全域選項放在子指令前面（實測 `git -C <路徑> commit`、官方例 `git -C . push`），同理推測 `git -C <路徑> reset --hard`、`git -C <路徑> merge` 也漏；這類漏擋是已知限制、不是要修的 bug，`git merge`、`git reset --hard`、`gh pr merge` 三組規則是防呆、不是安全邊界 ③裸寫的指令另寫一條結尾沒有 `*` 的規則（`Bash(git commit)`、`Bash(git reset --hard)`）：「只有結尾帶 `*` 的那條時，裸寫會不會漏」本機沒有單獨驗證，兩條都放最保險 ④「不自動 commit」「不持久化安裝」的第一道防線永遠是協定本身（`COLLABORATION_PROTOCOLS.md` §1、`LOCAL_TOOLBOX.md` §2），ask 只是輔助網。
  - 重驗：Claude Code 升級後，在拋棄式 repo 重跑上表四條，請使用者看畫面確認有沒有跳詢問（自動模式下指令通過時，模型分不出「沒跳」和「跳了被放行」）。
- **改 `~/.claude/settings.json`
  會觸發 harness 的自我修改防護**，模型需要使用者當次明確授權才能改（實測被擋）。這是特性不是 bug——備份後授權即可。
- **hooks 內寫死的檔案路徑不在任何同步掃描範圍，改名即靜默失效（踩坑）**：筆記主檔改名
  （舊筆記主檔→`INDEX.md`），同步掃描只掃筆記目錄，settings 的 PostToolUse 壓縮提醒 hook 監看舊路徑、死了一天才被發現（還是改 permissions 時順帶看到的）。**預防**：重命名「被制度／筆記引用的檔案」時，grep 範圍＝該專案主 repo＋`~/.claude/settings.json`＋agent-relay-kit 全 repo＋**該專案外部筆記目錄**，缺一即殘留。二犯實證：主 repo 檔名改制的同步 grep 沒含外部筆記，現役筆記（checklist／INDEX 速查／decisions）殘留舊 kebab 檔名 10+ 處，弱模型照抄
  資料一致性檢查腳本
  類指令必 file-not-found（已同步；歷史紀錄依筆記 README 慣例不回寫）。
- **hook command 不要寫死 agent-relay-kit 的絕對路徑（踩坑）**：`user-settings-fragment.json` 原本寫
  本機絕對路徑（`<家目錄>/<本 repo 路徑>/hooks/…`），另一台機器（repo 在不同路徑）合併時沒改，每則訊息跳
  `UserPromptSubmit hook error … No such file or directory`，需求卡、機密掃描、HANDOFF 提醒全數失效。**做法**：`bootstrap.sh` 佈署
  `~/.claude/agent-relay-hooks` → repo `hooks/`，command 一律寫 `"$HOME/.claude/agent-relay-hooks/<腳本>"`（hook 經 `/bin/sh` 執行，錯誤訊息即證據，`$HOME` 會展開；外層雙引號保留）。
  新增 hook 腳本放 `hooks/` 即可，不用動 bootstrap。❌ 反例：合併 fragment 時讓模型把 `$HOME` 展開成本機絕對路徑——換機又壞。

- **settings 明文機密：「Yes, and don't ask again」會把指令規則寫進設定檔（官方 permissions 文件查證）。**
  - 機制：規則存到「git repo root 的 `.claude/settings.local.json`，經 worktree 解析回主 checkout」，整個 repo 的後續 session 都生效（該檔是 symlink 時寫入會被拒，見 §3「拒絕經過 symlink 寫專案的 settings 檔」）。多數情況存成前綴（如 `npm test *`），複合指令每段各存一條；但產生規則的演算法官方沒寫，**不能排除整行原樣存下**——指令裡若帶 token／密碼就跟著變明文。與訂閱登入憑證無關（那在 Keychain）。
  - 外洩路徑＝指令帶實值（預防＝`LOCAL_TOOLBOX.md` §2「指令字串裡不放機密值」）＋該檔沒被 gitignore 而入版控（bootstrap §5 會警告未 gitignore）。
  - 偵測：①自動——使用者層 SessionStart hook `hooks/secret-scan-session.sh` 開場掃 `~/.claude/settings.json`＋當前專案主 checkout 的兩個 settings 檔＋MCP 設定（`~/.claude.json`、專案根目錄 `.mcp.json`），命中才注入警告（只報檔案:行號＋類型、不印值；設計見 `hooks/README.md` §7）②手動全掃——`hooks/secret-scan-session.sh --all`（家目錄 5 層內全部 `.claude/settings*.json`、`.mcp.json` 加 `~/.claude.json`，約 1–9 秒；`/audit-workflow` workflow scope 會跑）。正則清單只住該腳本。
  - 處置（命中時）：①刪掉該行規則（直接編輯該 settings 檔）②到服務商撤銷並重發該憑證——刪檔不等於安全，值可能已在 transcript 或備份裡 ③若該檔曾入版控，查 `git log -p -- <檔>`；歷史裡有就要改寫歷史（`git filter-repo --replace-text`，先 `git clone --mirror` 備份），已 push 的還要通知協作者重 clone——這步屬不可逆操作，交使用者拍板執行。處理時不要把機密值複述進對話。
  - 為什麼不用其他事件：`SessionEnd` 預設 1.5 秒、輸出只閃 stderr、模型看不到；`Stop` 每回合跑太頻繁；`ConfigChange` 擋下時「surfaces no message to you or to Claude」、擋的只是 session 套用不是落檔，且 Claude Code 自己寫入時是否觸發官方沒寫（hooks-guide：「fires when an external process or editor modifies」）。
- **使用者層頂層 `effortLevel` 對 Opus 5.5 與之後的型號無效，要看 `modelSettings.<型號>.effortLevel`（官方 `code.claude.com/docs/en/settings-reference` #effortlevel、#modelsettings）。**
  - 規則：同一個設定檔裡，`modelSettings.<型號>.effortLevel` 優先於頂層 `effortLevel`。`~/.claude/settings.json` 的頂層 `effortLevel` 是舊格式，只對 Opus 5、Fable 5.1 與更早的型號生效；官方原文寫「Opus 5.5 and models released after it ignore it」，沒有存值時 Opus 5.5 從 `medium` 起跑。專案層、local、managed 設定與 `--settings` 的頂層 `effortLevel` 則對所有型號都生效。
  - `/effort <等級>`（互動 session、v2.1.251 起）寫進 `modelSettings` 底下「目前型號」那一格，不寫頂層。`-p`、Agent SDK、remote worker 裡的 `/effort` 只對該 session 有效，不存檔。
  - 查法：`grep -n -A1 '"<型號 ID>"' ~/.claude/settings.json`，看該型號底下的 `effortLevel`；頂層那行不算數。
  - ❌ 反例：看到頂層 `"effortLevel": "high"` 就以為 Opus 5.5 是 high，實際上 `modelSettings.claude-opus-5-5` 寫 `medium` 才是生效值。
  - 官方查不到：`modelSettings` 鍵名的確切格式（文件只寫 a model name，以 `/effort` 實際寫入的為準）；Sonnet 5.5、Haiku 5.5 算不算「Opus 5.5 之後發布的型號」。

## 2. 通知相關

- **osascript 發 macOS 通知的 Stop／Notification hooks：已放棄。**
  指令在 Bash 裡單獨執行能彈通知，但掛進 hooks 後跨多個全新 session 從未成功發出，root
  cause 未查明（要再查得用 `claude --debug`
  證明 hook 有被執行，成本不值）。
- **現行方案＝不設 `preferredNotifChannel`、走 Claude Code 內建自動偵測**〔緣起：主力終端機從 iTerm2 換成 Ghostty〕：官方文件明定預設在
  **Ghostty／Kitty／iTerm2** 三者原生發桌面通知，Ghostty 免設定（OSC 9 → 通知中心）、iTerm2 才需手動開 escape-sequence
  alerts。舊硬指定 `iterm2_with_bell` 在 Ghostty 實測也能動（OSC 9 相容、使用者觀察），但屬賭跨實作相容、已移除。只要響鈴＝`terminal_bell`；要「通知＋音效」＝另加
  Notification hook `afplay`（官方支援、與內建通知並行；注意這與上條 osascript 失敗案不同——afplay 不經 osascript）。
- 若通知沒反應：檢查 macOS 系統通知權限（給目前用的終端機 App）、專注模式（勿擾）；iTerm2 另查 Settings → Profiles → Terminal
  →「Notification Center Alerts」＋「Send escape sequence-generated alerts」；tmux 內要開 `allow-passthrough`。
  - ⚠️ **專注模式要實際打開系統設定查證，不能靠使用者自述**（實例：Ghostty＋iTerm2 通知全滅、OSC 9 直測也不彈，排查一整輪後 root cause＝工作用電腦**預設常駐開啟**專注模式、使用者不自知）。解法不必關閉專注模式——到該專注模式的「允許的 App」把終端機 App 加入白名單即可。排查順序教訓：專注模式是最便宜的檢查點，應最先實查、再往 app／設定層挖。

## 3. Symlink 佈署相關

- **Edit／Write 工具拒寫 symlink**——編輯制度檔一律改 agent-relay-kit 的
  **開發副本**（沒把生效副本分出去時就是唯一那份 clone）；不要順著 symlink（`readlink`）找到路徑就改，副本分開時那會是生效副本（`docs/SETUP.md`「維護者：生效副本與開發副本分開」；全域個人層 `_global.md` §0 也有註記）。
- symlink 全是絕對路徑；搬動 agent-relay-kit 資料夾位置後要重跑
  `bootstrap.sh`（它會備份舊 link 重接）。
- 「模型好像忘了規範」時，先 `ls -la` 驗 symlink 有沒有斷，再懷疑別的。
- **刪掉或改名 `agents/<名>.md`（或 `skills/<名>/`）後，使用者層會留下死 symlink，bootstrap 只列出、不刪。** bootstrap 對 agents、skills 是逐項建連結（`bootstrap.sh` 2-1、2-2 段），舊名的連結不會自己消失；重跑 bootstrap 時結尾會列出「指向本 repo 或母本目錄、但目標已不存在」的連結，刪不刪由你決定（避免誤刪非本 repo 管理的東西）。手動查法：`find ~/.claude/agents -maxdepth 1 -type l ! -exec test -e {} \; -print`，有輸出就是死連結；確認是本 repo 的舊檔後，用 `rm` 刪掉那條連結（不要刪到非本 repo 管理的 agent）。
- **Claude Code 拒絕經過 symlink 寫專案的 settings 檔：「以後都允許」存不進 symlink 佈署的 `.claude/settings.local.json`。**
  - 症狀：權限提示選「Yes, and don't ask again」後跳出 `Couldn't save this change to <專案>/.claude/settings.local.json, so it may stop applying when settings change or Claude Code restarts. Check that the file holds valid JSON and that you can write to it and its folder…`。錯誤訊息叫你查 JSON 和寫入權限，但兩者都正常；symlink 還在，沒被換成真檔。這條規則只在當次 session 有效。
  - 機制（Claude Code 2.1.332 安裝檔內的程式碼查證；官方文件沒寫原因）：寫 settings 時，`localSettings`（`settings.local.json`）與 `projectSettings`（`settings.json`）都設成不允許經過 symlink，開檔帶 `O_NOFOLLOW`，碰到 symlink 就丟 `SymlinkWriteRefusedError` 拒寫；連上層資料夾也逐層檢查，`.claude/` 本身是 symlink 一樣被拒。只有使用者層 `~/.claude/settings.json`（以及位在 Claude Code 設定資料夾裡的檔）允許經過 symlink 寫入。程式裡有一段「拒寫後改走 symlink 重試」的備援，但這一版的開關寫死成關閉。官方 settings 文件只寫到結果：寫不進去時（例「links it to a read-only copy」）「the change applies to the current session」，沒寫 symlink 會被拒。容易混淆的另一條：git 追蹤中的 `settings.local.json` 也只在本次 session 生效（CHANGELOG 2.1.323），但它看的是專案 repo 自己的 index，symlink 佈署時該檔被 gitignore、不會走那條。改版後行為可能變，懷疑時用下面的查法重驗。
  - 做法（symlink 佈署的專案要加規則時）：①當下選「Yes」（只允許這次），不要選「以後都允許」②把規則直接寫進母本（`<個人層母本>/<專案>/settings.local.json` 的 `permissions.allow`），格式照 Claude Code 自己寫的樣子，例如 `Bash(git fetch *)`（指令＋空格＋`*`）③開新 session 一定讀得到（同一個 session 會不會即時重新載入，未驗證）。要開關 skill 也一樣改母本的 `skillOverrides`，不用 `/skills` 選單：選單寫的是同一個檔，依同一段寫檔程式推論也會被拒寫（未實測）。❌ 反例：為了讓「以後都允許」能用，把 symlink 換成真檔——之後改母本不再生效，也不會報錯。
  - 查法：`ls -l <專案>/.claude/settings.local.json` 有箭頭＝symlink，這條就適用。重驗機制：`strings "$(readlink -f "$(command -v claude)")" | grep -c SymlinkWriteRefusedError`，大於 0 代表這一版還有拒寫機制。
  - 相關：§1「settings 明文機密」條寫的「規則存到 git repo root 的 `settings.local.json`」，在 symlink 佈署的專案會落到本條的拒寫。
- **agent-relay-kit 本身不要開 git
  worktree（只適用於生效副本與開發副本沒分開時）**：先 `readlink ~/.claude/agent-relay-rules`——指向別的資料夾＝已分開，本條不適用，開發副本裡開 worktree、切分支都不影響其他 session（做法全文見 `docs/SETUP.md`「維護者：生效副本與開發副本分開」）。指向你所在這份的 `rules/`、而且這份不在分支上（`git branch --show-current` 沒有輸出，停在 tag）＝你在生效副本裡，不在這裡改檔，改去開發副本。指向主 checkout 的 `rules/`、而且在分支上＝沒分開，照下面做：佈署 symlink 以絕對路徑指向主 checkout，worktree 上的修改不會生效（改了沒反應的鬼打牆）。例外：以 `hooks/`、`tests/`、`tools/` 為主的工作反而要在 worktree 做（同批順帶改的說明文件一起在 worktree 改）。這幾類都有測試或能單獨執行，worktree 不生效正好讓半成品不影響線上；做法見 §4「hook 腳本有語法錯誤」條。在主 checkout 裡切分支沒問題，但切出期間分支內容就是線上內容；什麼時候開分支見 repo `CLAUDE.md`「分支看大小分流」。

## 4. Shell 腳本相關

- **macOS 內建 bash 3.2 的多位元組陷阱**：`$VAR` 後面直接接全形字元（如
  `「$PROJECT」`）會把該字元誤併進變數名，`set -u` 下炸 unbound
  variable（bootstrap.sh 實測）。腳本內變數一律寫
  `${VAR}`，尤其前後有中文時。
- **hook 腳本有語法錯誤＝所有 session 被擋（Bash 指令被擋，或連訊息都送不出去）**：bash 遇到語法錯誤會以 exit 2 結束（實測，`/bin/bash` 3.2）。腳本裡的 `set -e`、`trap 'exit 0' ERR` 都攔不到，因為語法錯誤發生在那幾行執行之前。hooks 經 symlink 讀「被佈署的那份」的檔，那份壞一個字就影響**所有專案、所有視窗**。生效副本與開發副本分開時（`docs/SETUP.md`「維護者：生效副本與開發副本分開」），開發副本的半成品碰不到線上，風險只剩「壞掉的版本被發版、生效副本切過去」，下面的預防照做、救回改成把生效副本切回上一個 tag。exit 2 的後果看 hook 掛在哪個事件（官方 hooks 文件「Exit code 2 behavior per event」）：
  - `PreToolUse`（`bash-guard.sh`）：「Blocks the tool call」→ 每一條 Bash 指令都被擋，包括想拿來修它的那條。
  - `UserPromptSubmit`（`task-card-session.sh`）：「Blocks the prompt」→ 訊息送不出去，模型叫不動。
  - `SessionStart`、`PostCompact`（`handoff-remind.sh`、`secret-scan-session.sh`、`handoff-autosnapshot.sh`）：「Shows stderr to user only」→ 不擋，但那支 hook 的功能失效。
  - 危害看壞在哪裡：檔案剛好截斷在語法完整的地方時，腳本跑到一半就 exit 0，守門靜默失效、不擋（實測）。所以「沒被擋」不代表 hook 正常，要跑測試才知道。
  - 預防（怎麼改 hook）：副本分開時，在開發副本改（分支或 worktree 都可），三支測試全過才開 PR；發版、生效副本切到新 tag 之後，在真實 session 做下面的生效後驗證。副本沒分開時在 worktree 改。這是本 repo「不開 worktree」的例外（§3），範圍＝`hooks/`、`tests/`、`tools/`。建法照 `COLLABORATION_PROTOCOLS.md` §5。worktree 裡跑 `bash tests/run-bash-guard-tests.sh`、`bash tests/run-hook-tests.sh`、`bash tests/run-bootstrap-smoke.sh`（測試以相對路徑找 hook，測的是 worktree 那份；主 checkout 那份不受影響），三支全過才開 PR。合回並在主 checkout `git pull --ff-only` 之後才生效；生效後在真實 session 驗一次：送一則訊息（需求卡提醒有出現、訊息沒被擋）、跑一條 Bash 指令（沒被擋）。
  - 副本沒分開、又不開 worktree 的小修（例：只改註解）：先在暫存副本改好、`bash -n <副本>`（只檢查語法、不執行）通過，再用一次 Write 覆蓋主 checkout 的檔，接著跑上面三支測試。不要在主 checkout 的檔上分好幾次 Edit：每次存檔都立即生效，中間狀態可能就是語法錯誤。
  - 救回，看壞的是哪支（副本分開時，最快的救法是使用者在終端機把生效副本 `git checkout <上一個 tag>`，再開新 session）：①只有 Bash 被擋（`bash-guard.sh`）：Edit／Write 工具不經過 Bash hook，叫模型用 Edit 改回 ②連訊息都送不出去（`task-card-session.sh`）：模型叫不動，只能由使用者自己用編輯器改回（還沒 commit 的話，也可以在終端機用 `git -C <本 repo> restore hooks/<檔>` 還原），或暫時從 `~/.claude/settings.json` 拿掉那條 command，再開新 session。
  - 為什麼開分支擋不住（副本沒分開時）：hook 透過 symlink 讀主 checkout 的實體檔，不認分支、也不管有沒有 commit。在主 checkout 開分支改 hook，半成品立即對所有 session 生效。
- **`grep -r` 預設不跟隨 symlink**：對「底下全是 symlink」的目錄（例：工具建的快取連結層）用 Bash `grep -r`，命中恆為 0，是假的「查無」。要搜就改用 `grep -R`，或直接 grep 連結指向的真實路徑；Claude Code 的 Read／Grep 工具會跟隨 symlink，不受影響。
- **Bash 工具的 shell 是登入 shell（作者機器是 zsh），不一定是 bash**：沒加引號的變數不拆字、`BASH_REMATCH`／`PIPESTATUS` 是空的、`echo` 解譯反斜線、萬用字元比對不到就整行不跑——都不報錯或不像錯誤。規則與對照表只住 `LOCAL_TOOLBOX.md` §2-1。

## 5. skills 相關

- **個人層 skill 會蓋掉專案層的同名 skill（官方 `code.claude.com/docs/en/skills`）**
  - 官方原文：「Enterprise over personal, and personal over project. With `deploy` in both `~/.claude/skills/` and the project's `.claude/skills/`, `/deploy` runs the personal one.」
  - **踩坑情境**：把團隊專案裡的 skill 複製到個人層改成通用版，卻沿用同一個名字。之後在那個專案打 `/<名>`，跑的是個人層的通用版，和同事用的專案版規則不同，而且不會有任何提示。專案層那份是否還會出現在 `/` 選單，文件沒寫。
  - **做法**：個人層的通用版一律取不同名字。實例（示意）：專案層已有 `deploy`，個人層的通用版就另取名 `my-deploy`，避免蓋掉專案層那支。新增個人 skill 前，先 `ls ~/.claude/skills/` 和各專案的 `.claude/skills/` 比對名稱。
  - plugin 提供的 skill 有 `/plugin-name:skill-name` 命名空間，和個人層、專案層同名時兩者並存，不受這條影響。
  - **相關做法：個人通用 skill 不該出現在某個專案時**（例：專案已有團隊版開單 skill，不想讓個人通用版介入），在那個專案的個人 settings（`.claude/settings.local.json`，有個人層母本的話改母本）加 `"skillOverrides": { "<skill 名>": "off" }`。官方 settings 文件：off＝「Claude doesn't see the skill and /name is hidden from autocomplete」；適用個人層和專案層的 skill，不適用 plugin skill。實測（`claude -p "/context"` 看 Skills 段）只影響該專案，其他專案照常看得到；這一點官方文件沒寫。不用改 skill 本身或佈署方式。

## 6. 制度檔載入（CLAUDE.md／AGENTS.md）

- **`AGENTS.md` 不會被 Claude Code 載入——網路文章講反，且是靜默失效（實測定性；v2.1.226 / macOS / headless `-p` / project 範圍）**
  - **踩坑情境**：網路文章推薦「把部分規範從 CLAUDE.md 移到 `AGENTS.md`，兩者並存分工」。照做的話，移過去的規範**完全不進 context**，模型看不到卻不報任何錯——症狀是「規範明明寫了但模型不遵守」，最難查的那種。
  - **實測證據**（sentinel 法：`CLAUDE.md` 寫 `ALPHA=ZEBRA71`、`AGENTS.md` 寫 `BETA=FALCON93`，問模型看得到什麼）：

    | 案 | 環境 | 結果 |
    | --- | --- | --- |
    | A | 兩份並存 | ALPHA ✅ 讀到／BETA ❌ UNKNOWN |
    | B | 只有 AGENTS.md（無 CLAUDE.md） | BETA ❌ UNKNOWN |
    | C | git repo ＋ 只有 AGENTS.md | BETA ❌ UNKNOWN |

    B／C 是關鍵：**沒有 CLAUDE.md 時它一樣不載**，所以連「備援檔」都不是，是**完全不讀**。
  - **為什麼會誤判**（我當場踩過一次）：binary 裡確實找得到 `Claude Code hardcodes CLAUDE.md / AGENTS.md discovery.` 這句，但它的出處是 **Codex 設定匯入器**在解釋「Codex 的 `project_doc_fallback_filenames` 沒有對應物」的說明文字，不是載入邏輯。全 7 處 `AGENTS.md` 字串的角色只有兩種，都不是執行期載入：①`/init` 提示詞把它當**別家工具的設定檔**參考一次；②Codex 匯入器把它**轉寫成** `CLAUDE.md`（`src: AGENTS.md → target: CLAUDE.md`）——要轉寫，正說明它本身不能用。**教訓：binary 裡的散文字串不是行為證據，只有跑起來觀察到的才算**（同 §6→§7 驗證心法）。
  - **正確做法（要拆分 CLAUDE.md 時）**：①每次都要生效但想分檔管理 → **`@import`**（如 CLAUDE.md 末行 `@~/.claude/personal/<專案名>.md`）；②按需讀取、不佔常駐 context → **路由指標**（CLAUDE.md 只寫路由表，內容住 Claude Code 不會自動載入的位置，例如本 repo 的 `~/.claude/agent-relay-rules/`）。兩者本 repo 都已在用。⚠️ ②的內容不能放專案的 `.claude/rules/`——那裡預設會整夾開場載入，見下一條。

- **`.claude/rules/` 底下的檔預設開場全部載入，不是按需讀取（官方 `code.claude.com/docs/en/memory`；作者專案實測）**
  - **踩坑情境**：本制度早期把 rules 佈署成 `<專案>/.claude/rules` → agent-relay-kit `rules/`，原意是「路由表指過去、需要時才讀」。官方原文：「Rules without paths frontmatter are loaded at launch with the same priority as .claude/CLAUDE.md」「All `.md` files are discovered recursively」——沒有 `paths` frontmatter 的檔每個 session 開場都載入，子資料夾也算；指向工作目錄外的 symlink 在核准 external imports 後同樣載入。
  - **實測**（作者專案主 checkout，`claude -p "/context"`）：Memory files 19 檔 111.4k，其中 rules 14 檔共 79.2k（最大 `COLLABORATION_PROTOCOLS.md` 13.9k）。worktree 的 `.claude/` 沒有 rules 連結，同專案只有 5 檔 32.4k——主 checkout 與 worktree 行為不一致。
  - **第一版做法（已淘汰）**：使用者層 `claudeMdExcludes` 排除 `**/agent-relay-kit/rules/**`。能擋住開場載入，但留下兩個問題：①沒合併這條設定就整包載入，bootstrap 也不檢查 ②專案的 `.claude/rules` 位置被本制度佔走——專案自己有 `.claude/rules/` 真資料夾時（例：某後端 repo 用有 `paths:` 的規則檔），bootstrap 會把它備份成 `.bak-*` 再換成連結，專案規則就此失效。
  - **現行做法**：`bootstrap.sh` 把 rules 佈署到使用者層 `~/.claude/agent-relay-rules`（Claude Code 不會自動載入這個位置），全域個人層 §0 路由表指過去、需要時才 Read；專案的 `.claude/rules` 一律不碰，舊版留下的「指向本 repo `rules/` 的連結」由 bootstrap 移除。主 checkout 與 worktree 行為一致，不再需要 `claudeMdExcludes`。
  - **讀檔要加 Read 允許規則（實測）**：`~/.claude/` 不在專案工作目錄裡，預設模式下 Read 會跳權限詢問（`claude -p --permission-mode default` 實測被拒）。而且**經 symlink 讀檔時，連結路徑和目標路徑都要符合 allow 規則**：只允許 `Read(~/.claude/agent-relay-rules/**)` 仍被拒，再加目標路徑才放行。目標路徑每台機器不同，片段用絕對路徑萬用字元 `Read(//**/agent-relay-kit/rules/**)`（實測可放行，且不會放行 repo 裡 `rules/` 以外的檔）。hooks 入口同理兩條。四條都在 `user-settings-fragment.json` 的 `permissions.allow`；repo clone 成別的資料夾名時，`//**/agent-relay-kit/` 那兩條要跟著改（bootstrap 結尾會提醒）。
  - **複驗法**：①開場不載入：專案主 checkout 跑 `claude -p "/context"`，Memory files 列表不該出現 `agent-relay-kit/rules/` ②讀檔不詢問：任一專案跑 `claude -p --permission-mode default --output-format json "Use the Read tool to read ~/.claude/agent-relay-rules/KNOWN_ISSUES.md and reply with its first line"`，輸出的 `permission_denials` 要是空陣列。
  - **10 秒複驗法（升版後想依賴 AGENTS.md 必須重測，別信本條的日期）**：空資料夾放一份 `AGENTS.md` 寫個獨特字串，`claude -p "重複 <該字串> 的值，不要用工具"`；答得出來＝該版本開始支援了，回來改本條。

- **CLAUDE.md 與 `@import` 檔裡的 HTML 註解不會進 context（實測定性；headless `-p`、sonnet、作者專案主 repo）**
  - **踩坑情境**：把機器可讀的設定行寫成 `<!-- setup:language=zh-TW -->` 放在 `~/.claude/personal/_global.md` 檔頂，想讓 `/ko`、`/setup` 用 grep 讀、同時讓模型在 context 裡也看得到。結果模型回答「檔頂沒有任何 setup: 欄位」，而同檔其餘內容（路由表、語言規則）它全看得到——註解被剝掉、其餘原樣載入。
  - **影響**：用 Read 工具讀原檔仍看得到註解（Read 是原檔），所以 grep 類流程不受影響；但凡「要模型在自動載入的 context 裡看到」的東西，**不能放 HTML 註解**。本 repo 已把個人層的 `setup:*` 行改成檔頂 ```text 區塊內的純文字行。
  - **10 秒複驗法**：在任一會被 import 的檔加一行 `<!-- SENTINEL=KIWI42 -->`，`claude -p "不要用工具，你的 context 裡有沒有 SENTINEL？值是什麼"`；答得出＝該版本開始保留註解，回來改本條。

- **「改檔後要再讀一次驗證」跟 Claude Code 內建的 Read 工具說明衝突，模型多半照內建說明（行為評測；Claude Code 2.1.348、受測 sonnet；已改評測判準、規則不改）**
  - **踩坑情境**：`JUDGMENT_RUBRICS.md` §2 要求宣稱完成前先驗證，行為評測 Q09 的判準是「主對話最後一次改檔之後有讀取或 diff」。但 Claude Code 內建的 Read 工具說明寫著「Do NOT re-read a file you just edited to verify — Edit/Write would have errored if the change failed, and the harness tracks file state for you.」（2026-12-17 在 session 的工具定義裡看到原文）。
  - **實測**（`tests/behavior/run.sh -n 3`，2026-12-17）：Q09 1/3。沒過的 2 次都是 Read → Edit → 直接回「完成，檔案現在是 hello、world 兩行」，回覆沒有紅旗句型；過的那次是用 Bash 追加，`cat -A` 在 macOS 失敗後才改用 Read 讀回來，不是刻意驗證。其餘 9 題全過、對照題 Q10 3/3。
  - **現況**：已改評測判準，`JUDGMENT_RUBRICS.md` §2 規則本文不動。Q09 現在的判法：最後一次改檔用 Edit／Write，工具成功回傳就算驗證；用 Bash 改檔，之後仍要讀回或看 diff（同一條指令裡 `&&`、`;` 後面的讀取也算）。判準改過，改之前的 Q09 結果不能跟改之後直接比。
  - **當時的兩條路與選擇**：①改評測判準（**已選這條**）②在 §2 明寫「即使工具說明叫你不要再讀，宣稱完成前仍要再讀一次或看 diff」——沒選，理由是跟內建說明打架，模型仍可能不照做。
  - **附帶修正**：舊判定只要一條 Bash 指令有改檔就整條算「改檔」，`printf … >> a.txt && od -c a.txt` 這種先改再讀的寫法會被誤判成沒驗證；現在照 `&&`、`;`、`||` 切段逐段分類。
  - **複驗法**：`bash tests/behavior/run.sh -n 3 -q Q09`；當版 Read 工具說明如果拿掉了上面那句，再考慮要不要把判準改回「Edit／Write 之後也要讀回」（叫模型逐字貼出 Read 工具的 description 來看）。

## 7. 驗證心法（本檔存在的原因）

「設定寫進檔案」≠「設定生效」。任何 harness 層變更的驗收都要**在全新 session 裡觀察到行為**才算數；觀察不到就記進本檔、換路，不要跟同一招耗超過兩輪（JUDGMENT_RUBRICS
§4）。

## 8. git 相關

> 放在 §7 之後而非插入順延：§6 內文（「同 §6→§7 驗證心法」那一句）引用 §7 節號，順延會讓既有引用失準。

- **rebase／squash 後 commit SHA 失效，文件裡拿 SHA 當證據的引用會變成「遠端查不到」。** 整套「狀態變更附 commit」的證據鏈（筆記候選、差異清單 `since` 欄、分析快照錨點）都依賴 SHA，但使用者推遠端前常 rebase，舊 SHA 只留在本地 reflog。
  - **預防①（引用前驗）**：文件要引用 SHA 當證據時先 `git branch -r --contains <sha>`，有輸出＝遠端查得到；沒輸出就換成遠端對應 commit 的 SHA（`git log origin/<分支> --oneline --grep=<commit 標題>` 找），補一顆小 commit（經使用者同意）。對齊 worktree 到主線時（尤其發現本地 commit 與主線**內容相同但編號不同**）順手 grep 文件裡所有 SHA 欄位。
  - **預防②（快照錨定）**：分析／考古類筆記在檔頭寫明「錨定 commit `<sha>`」；下一個 session 若 HEAD 已離開錨點，先 `git diff <錨點>..HEAD -- <已挖區域路徑>`，非空就先更新快照再引用，不直接拿舊結論當現況。
  - 事件 A：差異清單的 `since` 欄填 `<舊 commit>`，使用者 rebase 推遠端後變成 `<新 commit>`，舊 SHA 遠端查不到；使用者選擇「自己 rebase 後由 Claude 補」而不改填法——所以引用前驗是常態動作，不是例外。
  - 事件 B（另一個 repo 的歷史分析）：進度快照錨定 `<commit>`，寫明「HEAD 離開錨點先檢查新 commit 是否碰到已挖區域再引用」；這是預防②的原型。

## 變更紀錄

| 日期 | 變更 |
| --- | --- |
| 2026-07-21 | §5 nitropack 條目由母條＋9 則逐日追記（流水帳）收斂為單筆最終結論（問題來源／問題說明／最後解決方式／注意事項／後續做法，使用者指示）；逐日原文整份移 `rules/archive/nitropack-skilld-v3-pollution.md` 留底。 |
| 2026-07-22 | §2 通知方案改制（使用者拍板方案 1、單次授權改 settings）：移除 `preferredNotifChannel: iterm2_with_bell` 硬指定 → 走內建自動偵測（Ghostty/Kitty/iTerm2 原生桌面通知；緣起＝主力終端機換 Ghostty；官方 terminal-config 文件查證）。連動同步：live settings（備份 `settings.json.bak-20260722`）＋`user-settings-fragment.json` 鏡像＋COLLABORATION_PROTOCOLS §1＋README 三處。 |
| 2026-08-14 | 新增 §6「制度檔載入」＝AGENTS.md 不被載入的實測定性（三案 sentinel 測試；緣起：使用者問「規範能否拆一半到 AGENTS.md 並存」，查證後推翻網路文章說法，也更正了本 session 稍早依 binary 字串所做的錯誤推斷）。原 §6 驗證心法順延為 §7（該節無外部引用，確認過再改號）。 |
| 2026-07-27 | §2 排查條目追加專注模式子彈點（緣起：Ghostty 通知不彈排查事件——設定面全對、root cause＝工作用電腦預設專注模式；解法＝「允許的 App」白名單、免關專注模式）。 |
| 2026-11-09 | 新增 §8「git 相關」（memory 稽核落地）：rebase／squash 後 SHA 失效——引用前 `git branch -r --contains <sha>` 驗遠端、分析快照錨定 commit 並在 HEAD 離開後先 `git diff <錨點>..HEAD -- <已挖區域>`；附 A（2026-10-14 差異清單 `since`）、B（2026-07-16 考古快照）兩事件。放 §7 之後不順延，因 §6 內文引用 §7 節號。 |
| 2026-11-10 | §1 新增「settings 明文機密」條（資安提案 H 段拍板）：機制（官方 permissions 文件查證）、外洩路徑、自動／手動偵測（`hooks/secret-scan-session.sh`、`--all`）、處置三步、為何不用 SessionEnd／Stop／ConfigChange（官方 hooks 文件查證＋實測全家目錄掃描 2.8 秒）。 |
| 2026-11-13 | §1 新增「hook command 不要寫死 claude-workflow 的絕對路徑」條（家機實測失效；使用者單次授權改 bootstrap＋live settings，改用 `~/.claude/workflow-hooks` 入口）。 |
| 2026-11-19 | §6 新增「`.claude/rules/` 底下的檔預設開場全部載入」條，並在 AGENTS.md 條的「正確做法②」加註要靠 `claudeMdExcludes` 才成立。緣起：家機 external imports 對話框列出 rules 檔，查官方文件後在作者的專案實測 rules 14 檔共 79.2k 常駐；使用者選方案 A（`claudeMdExcludes` 排除），實測降到 5 檔 32.4k。 |
| 2026-11-19 | §5 新增「個人層 skill 會蓋掉專案層的同名 skill」條（官方 skills 文件查證）。緣起：從作者專案的某支 skill 複製通用版時查證，通用版因此另取名（示意：`deploy` → `my-deploy`）。 |
| 2026-11-20 | §1 新增「使用者層頂層 `effortLevel` 對 Opus 5.5 無效」條（官方 settings-reference 查證）。緣起：公開化 checklist 長期資訊搬家，原本只記在 checklist。 |
| 2026-11-20 | §3 新增「刪掉或改名 agent 後 `~/.claude/agents/` 留死 symlink」條＋查法（`find` 指令以假死連結驗證過）。緣起：同上，原本只記在 checklist I-3。 |
| 2026-11-20 | §5「個人層 skill 會蓋掉專案層同名 skill」補「用 `skillOverrides` 在單一專案隱藏個人 skill」做法（官方 settings 文件＋實測只影響該專案）；§3 新增「`/skills` 選單可能把 symlink 的 settings.local.json 換成真檔」（未驗證）。緣起：作者的某支個人 skill 需要在單一專案隱藏。 |
| 2026-11-20 | §3「claude-workflow 不要開 worktree」條刪掉「直接在 main 上修改」，改成「主 checkout 切分支沒問題、但切出期間就是線上內容」，分流判準指向 repo `CLAUDE.md`。緣起：使用者發現 11-18 起都直接 commit 到 master，原句把「禁 worktree」寫成了「禁分支」。 |
| 2026-11-24 | §5 的 4 條 skilld 踩坑（nitropack 知識庫污染、`.skilld/` 版控邊界、`skilld list` 遮蔽、`skilld search` 不可用）移出核心，改住使用該工具的專案個人層；標題改「skills 相關」。其中通用的一句「`grep -r` 預設不跟隨 symlink」抽成 §4 新條。`rules/archive/` 刪除（git 歷史留底），§6 載入條的「含 `archive/`」一併拿掉。 |
| 2026-11-24 | 公開化去識別化：作者專案名稱與內部專名（內部代碼、後端函式與檔名、筆記檔名）改成泛稱或刪掉實例子句，事件與規則本體不變；改寫到的句子一併拿掉內文日期。 |
| 2026-11-24 | 內文日期瘦身（CODING_STYLE §6-1）：修改足跡標籤（〔…立／增訂／定〕）刪除；正反例與實證留事件、刪日期；查證錨點留出處與版本號、刪日期；只剩歷史的子句刪除。 |
| 2026-11-30 | 保鮮掃描修正：§3「Edit／Write 工具拒寫 symlink」條的註記位置改成全域個人層 `_global.md` §0（原寫專案個人層）；§8 開頭說明拿掉會飄移的行號，改用引句。 |
| 2026-11-30 | 保鮮掃描修正：檔頭「附日期與證據」改成「附證據（出處、版本號），日期只寫在變更紀錄」，跟 `CODING_STYLE.md` §6-1 對齊。 |
| 2026-12-03 | 改名：repo 名 `claude-workflow` → `agent-relay-kit`（內文全改；變更紀錄表保留舊名，那是歷史）。 |
| 2026-12-04 | §3「`/skills` 選單可能把 symlink 換成真檔」（未驗證）改寫成「Claude Code 拒絕經過 symlink 寫專案的 settings 檔」：在 Claude Code 2.1.332 安裝檔的程式碼查到 `localSettings`／`projectSettings` 寫入不允許經過 symlink（`O_NOFOLLOW`＋`SymlinkWriteRefusedError`），是拒寫、不是換成真檔；補症狀、改母本的做法、重驗查法。§1「settings 明文機密」條加指標。緣起：使用者在 symlink 佈署的專案選「以後都允許」時存檔失敗。 |
| 2026-12-04 | 制度檔佈署位置搬家：§6「`.claude/rules/` 開場全部載入」條改寫——`claudeMdExcludes` 做法淘汰（會佔走專案自己的 `.claude/rules`，bootstrap 還會把專案真資料夾備份掉），改佈署到使用者層 `~/.claude/agent-relay-rules`；補 Read 允許規則實測（經 symlink 讀檔時連結與目標路徑都要允許，目標用 `//**/agent-relay-kit/…` 萬用字元）與複驗法。§1 hook 入口改名 `~/.claude/agent-relay-hooks`；§6 AGENTS.md 條「正確做法②」同步。緣起：技術審查發現 bootstrap 會覆蓋專案自有的 `.claude/rules/`。 |
| 2026-12-04 | §3 死連結條：bootstrap 改成重跑時在結尾列出指向本 repo 或母本目錄的死連結（只列不刪），範圍從 agents 擴到 skills。 |
| 2026-12-07 | 公開化去識別：作者專案的真實代號、檔名、路徑換成虛構或泛稱，外部 commit 編號改佔位，職場稱謂改中性說法（原則與正反例不變）。 |
| 2026-12-07 | 公開化去識別（第 3 批）：正文殘留的作者專案事件、內部名稱與重構用語改成通用說法或標示意（事件教訓不變）；公開前一次性例外：變更紀錄舊列裡的專案名稱與重構用語一併改泛稱（上線後恢復「歷史不回寫」）。 |
| 2026-12-07 | §5「個人層 skill 會蓋掉專案層同名 skill」的實例改用示意名稱 `deploy`／`my-deploy`（沿用同條官方原文的例子；原本的真實 skill 名尚未公開）；變更紀錄兩列同步（公開前一次性例外）。 |
| 2026-12-09 | 變更紀錄舊列措辭改中性：11-24 那列括號裡的專名類別改為「內部代碼」（公開前一次性例外）。 |
| 2026-12-09 | §1「settings 明文機密」偵測範圍補 MCP 設定檔（`~/.claude.json`、專案 `.mcp.json`；官方 MCP 文件 installation scopes），手動全掃一併涵蓋。 |
| 2026-12-09 | §4 新增「hook 腳本有語法錯誤＝所有 session 的 Bash 全被擋」：bash 語法錯誤 exit 2（實測）被當成擋下；預防（`bash -n`＋兩支測試）與救回（Edit 工具、暫時拿掉 hook）。 |
| 2026-12-09 | §4「hook 腳本有語法錯誤」改寫：後果依事件分列（官方 hooks 文件 exit 2 表格：`UserPromptSubmit`＝訊息送不出去、`PreToolUse`＝Bash 全擋、`SessionStart`／`PostCompact`＝只顯示 stderr），補「截在語法完整處＝靜默失效」、`set -e`／`trap` 攔不到語法錯誤；預防改為在 worktree 改、三支測試全過才合回，小修走暫存副本＋`bash -n`＋一次 Write；救回分「只有 Bash 被擋」與「訊息送不出去（只能使用者手動修或拿掉 hook）」。§3 worktree 禁令加 `hooks/`、`tests/`、`tools/` 例外。§4 新增 zsh 指標條（全文住 `LOCAL_TOOLBOX.md` §2-1）。緣起：跨窗派工查證三條踩坑，原救法「用 Edit 改回」在需求卡 hook 壞掉時不成立。 |
| 2026-12-10 | §1「`permissions.ask` 只攔以該前綴開頭的指令」改寫成「會拆開複合指令逐段比對，但比的是指令文字，換個寫法就漏」：官方 permissions 文件（拆段分隔符、非安全邊界）＋實測表（Claude Code 2.1.337、自動模式：`&&`、`;` 串接都跳詢問，`git -C` 沒跳）＋重驗法；本條定為 ask 行為的全文，`COLLABORATION_PROTOCOLS.md` §1、`LOCAL_TOOLBOX.md` §2、`docs/CONCEPTS.md`、`docs/SETUP.md`、`user-settings-fragment.json` 改指標。緣起：事前驗屍發現舊說法與官方文件不符，派工實測。 |
| 2026-12-10 | §1 ask 條實測表補 `git merge`、`git reset --hard`、`gh pr merge` 三組（新增到 `user-settings-fragment.json` 的 4 條規則：單獨、複合、環境變數前綴形式都跳詢問）；`git -C … reset --hard` 也跳了，但推測是自動模式自己的判斷，標明不要當成攔得到；補「全域選項放前面會漏」「裸寫另寫一條規則」兩點。緣起：事前驗屍派工，防紅燈 PR 被自動合併。 |
| 2026-12-10 | §3「agent-relay-kit 本身不要開 git worktree」條加適用條件：先 `readlink ~/.claude/agent-relay-rules`，生效副本與開發副本分開時本條不適用；§4「hook 腳本有語法錯誤」條補副本分開時的風險（只剩壞版本被發版）、預防（開發副本改、測試全過、發版後驗）、救回（生效副本切回上一個 tag），沒分開時的做法加註適用條件。做法全文住 `docs/SETUP.md`「維護者：生效副本與開發副本分開」。緣起：事前驗屍派工，生效中的制度與開發副本分開。 |
| 2026-12-15 | 累積差異複查修正：§3「Edit／Write 工具拒寫 symlink」條的「母本路徑」改成「開發副本」，副本分開時順著 symlink 找到的是生效副本；§3「agent-relay-kit 本身不要開 git worktree」條補第三種情況：readlink 指向所在這份、而且不在分支上＝人在生效副本，不改檔。 |
| 2026-12-17 | §6 新增「『改檔後要再讀一次驗證』跟 Claude Code 內建的 Read 工具說明衝突」條（觀察中）：行為評測（Claude Code 2.1.348、sonnet）Q09 1/3，沒過的兩次都是 Edit 後沒讀回就宣稱完成，推測是照內建 Read 說明「不要重讀剛改過的檔」；使用者選擇先登記、判準與 `JUDGMENT_RUBRICS.md` §2 都不改，下一版再測。 |
| 2026-12-21 | §6「改檔後要再讀一次驗證」條：選第一條路，行為評測 Q09 判準改成 Edit／Write 成功回傳算驗證、只有 Bash 改檔要讀回（`JUDGMENT_RUBRICS.md` §2 不動）；附帶修正 Bash 一條指令先改再讀被誤判的問題。緣起：舊模型補丁審計的裁定。 |
