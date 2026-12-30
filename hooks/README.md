# hooks/ — HANDOFF 自動快照與壓縮後提醒（筆記模組的 hooks）＋需求卡注入＋開場機密掃描＋Bash 指令守門＋子代理硬規則注入＋跨 repo 改檔詢問

> **這份檔案是什麼**：`hooks/` 底下 HANDOFF 三支腳本的用途、設計緣由、為什麼是兩支、怎麼開關與驗收（§1–§5）；需求卡注入 hook 見 §6、開場機密掃描見 §7、Bash 指令守門見 §8、子代理硬規則注入見 §9、跨 repo 改檔詢問見 §10。
> **寫給誰**：日後想知道「這些 hook 在幹嘛、能不能拆」的人。
> **權威分工**：HANDOFF 的格式與硬規則住 `rules/COLLABORATION_PROTOCOLS.md` §3；hook 的掛載設定住
> `user-settings-fragment.json`（鏡像）與 `~/.claude/settings.json`（live）；本檔只講「為什麼這樣設計」。
> **緣起**：使用者問「context 壓縮前的處理要怎麼做」，查官方 hooks 文件後定案、實作。

## 1. 要解決的問題：換窗靠人記得

session 做到一半 context 滿了被壓縮，壓縮後模型手上只剩一份摘要，而 `HANDOFF.md` 還停在上一次收尾的內容。
這時沒人想到要補寫換窗，剛才那段工作的現況就只活在摘要裡，session 一關就沒了。
歷史上 🔔 段長到 222 行，一部分就是「怕漏而不敢刪」的結果。

解法：把「壓縮」這個事件本身變成機械觸發點——**壓縮時機器先把現場抄下來，醒來時先去看那張紙，不靠人記得。**

## 2. 為什麼是兩支，不是一支

壓縮有「剛完成」與「新 context 開場」兩個時間點，各自只能做一件事（官方 hooks 文件查證）：

| 時間點 | hook 事件 | 它能拿到什麼 | 它做不到什麼 | 所以用來做 |
| --- | --- | --- | --- | --- |
| 壓縮剛完成 | `PostCompact`（matcher `manual`／`auto`） | stdin 有 `compact_summary`＝壓縮產生的摘要全文 | stdout **不進** context，無法提醒模型 | **寫檔**：摘要原樣寫進 HANDOFF 底部「⚙️ 自動快照」段，只留最新一份 |
| 壓縮後新 context 開場 | `SessionStart`（matcher `compact`） | 可把一行純文字 stdout **注入**模型 context | 拿不到摘要內容 | **提醒**：「你剛被壓縮過，先 Read HANDOFF 並回報開工摘要再繼續」 |

一支負責留底、一支負責叫醒，缺一邊都不完整。

**為什麼不用 PreCompact**：它收到的是 `transcript_path`，沒有摘要；stdout 不進 context；exit 2 還會**阻止壓縮**（自動壓縮時可能讓 context 失控）。解析 transcript JSONL 官方明言格式不穩定、寫入有延遲。所以不用。

## 3. 三支腳本

| 檔 | 事件 | 做什麼 |
| --- | --- | --- |
| `handoff-locate.sh` | （被另兩支 source） | 三跳定位 HANDOFF：①`git worktree list` 第一行＝主 checkout → ②專案 root `CLAUDE.md` 的 `@~/.claude/personal/<專案名>.md` 取專案名 → ③本機設定檔 `agent-relay-kit.local` 的 `notes_dir.<專案名>` 取筆記目錄（經 `tools/machine-paths.sh`） → `<notes_dir>/HANDOFF.md`。**任一跳失敗＝靜默 exit 0**，不報錯、不建檔。 |
| `handoff-autosnapshot.sh` | `PostCompact` | 只替換 `<!-- handoff:auto:start -->`～`<!-- handoff:auto:end -->` 之間：第一行 `> 自動快照：<ISO 時間>・trigger=<manual\|auto>・session=<前 8 碼>`，空一行，接摘要全文。人工段一個位元不動；先寫暫存檔再 `mv` 原子覆蓋。 |
| `handoff-remind.sh` | `SessionStart`（`compact`） | HANDOFF 存在就 stdout 一行：「⚙️ context 剛壓縮過。繼續前先用 Read 讀 <絕對路徑> 並回報開工摘要（人工段優先、自動快照段次之）」。 |

「靜默退出」是刻意的：沒接筆記模組的專案、還沒跑 `/setup` 的機器、不論選哪個筆記 profile 都一樣零影響；順序顛倒（先合併 hooks 再 `/setup`）也不會壞。

## 4. 跟其他機制的關係

- **跟自動壓縮開關**：Claude Code 預設會自動壓縮；如果你在使用者層設了 `autoCompactEnabled: false`（作者的設定），它只擋自動觸發，手動 `/compact` 仍會觸發這兩支；若日後設定漂了、自動壓縮又開了，它們就是安全網。
- **跟 `/ko` 與 40 行上限**：自動快照段是機器寫的，**不算在人工段 40 行內**、也不取代人工段。它是「壓縮當下的現場紀錄」，人工段才是收尾時整理過的版本；`/ko` 讀 HANDOFF 時人工段優先、自動快照段次之。
- **跟多 session**：hook 只寫自動快照段、不碰人工段與戳記，所以不受協定 §5-1「落帳 session」限制；兩個 session 都壓縮時，自動快照段只留最後一份——這是可接受的，它本來就是點時快照。

## 5. 開關與新機

- **掛載**：`user-settings-fragment.json` 的 `hooks.PostCompact` 與 `hooks.SessionStart` 兩段（command＝`"$HOME/.claude/agent-relay-hooks/<腳本>"`；`~/.claude/agent-relay-hooks` 是 `bootstrap.sh` 佈署的 symlink、指向本目錄，所以 repo 放在哪台機器、哪個路徑都不用改 command。早期硬編本機絕對路徑，換一台機器就全數失效）。合併進 `~/.claude/settings.json` 後**開新 session 才生效**（`rules/KNOWN_ISSUES.md` §1）。
- **不想要**：刪掉 `hooks.PostCompact` 整段，以及 `hooks.SessionStart` 裡 `matcher: "compact"` 那一組（`handoff-remind.sh`）即可；`SessionStart` 的 `startup|resume|clear` 那組是需求卡（§6）與密鑰掃描（§7），不要一起刪。HANDOFF 的自動快照段留空，其餘制度照常。
- **驗收**：在該專案開一個拋棄式新 session，聊兩句後打 `/compact`，看 ①HANDOFF 底部出現 `> 自動快照：…trigger=manual` 加摘要 ②壓縮後模型第一句去讀 HANDOFF 並回報開工摘要。
- **離線測試配方**（不開 Claude）：複製 HANDOFF 到 scratchpad，`HANDOFF_TEST_MODE=1 HANDOFF_OVERRIDE=<複本> hooks/handoff-autosnapshot.sh`（兩個變數都要設，只設 `HANDOFF_OVERRIDE` 會被忽略），stdin 餵一行 JSON（`printf '%s' '{"session_id":"x","cwd":"<主 repo>","hook_event_name":"PostCompact","trigger":"manual","compact_summary":"測試"}'`，⚠️ 用 `%s` 不要讓 printf 轉義）。

## 6. 需求卡注入（`task-card-session.sh`＋`task-card.md`）

> 跟 §1–§5 的 HANDOFF 模組無關，同住 `hooks/` 是因為「hook 腳本集中一處」。

- **要解決的問題**：派工前使用者與 agent 認知有落差；規則只寫在 `CLAUDE.md` 時，長對話中會被淡忘，也只對單一 repo 生效。
- **做法**（全域，掛 `~/.claude/settings.json`；兩事件的 plain-text stdout 都會注入 context，官方 hooks 文件查證）：

  兩事件掛**同一支** `task-card-session.sh`，腳本依 stdin 的 `hook_event_name` 分流：

  | 事件 | 注入什麼 |
  | --- | --- |
  | `SessionStart`（matcher `startup\|resume\|clear`） | `task-card.md` 全文一次 |
  | `UserPromptSubmit` | 至多兩行：①「📋 新任務先交需求卡，格式見 <task-card.md 絕對路徑>」②語言提醒（見下方「語言提醒」） |

- **為什麼分兩種注入量**：每輪注入全文太耗 token（使用者拍板）；開場給全文、每輪一行提醒，淡忘時模型可照路徑 Read 全文。
- **為什麼一支腳本**：兩段做的是同一件事（印模板，只差全文或一行），共用「模板在哪、jq 檢查、讀 stdin」；收成一支讓模板位置只住一處（使用者拍板）。對照 §2：handoff 拆兩支是因為兩段邏輯完全不同（寫檔 vs 提醒）。未知或缺 `hook_event_name`＝無輸出。
- **為什麼不含 `compact`**：壓縮後 `handoff-remind.sh` 已注入「先讀 HANDOFF」，不疊加兩份開場注入；腳本內也再檢查 `source`，matcher 漂了仍不會疊。壓縮後全文可能不在 context，靠每輪那一行提醒＋路徑補位。
- **單一資料源**：需求卡規則全文只住 `task-card.md`；改規則改那裡，腳本不用動。`CLAUDE.md` 該節只留指標。
- **與派工的關係**：卡片的「目標／完成的樣子」＝`rules/DELEGATION_TEMPLATES.md` 三件套的前兩件（目標動機／驗收條件），流程位置見 `rules/SESSION_LOOP.md` §1–§2。
- **不注入需求卡那行**（`UserPromptSubmit`）：開頭是「開始派工」「不要派工」「先放著」（後面接補充也算）、slash command（`/名稱` 後接空白或結尾；`/Users/…` 這類路徑開頭的訊息照常注入）、空訊息。「新任務 vs 追問」hook 判斷不了，寫在 `task-card.md` 開頭交給模型判斷。
- **語言提醒**（`UserPromptSubmit` 第二行）：
  - 要解決的問題：語言規則只住全域個人層 `_global.md`，在 session 開頭載入一次；長 session 後段、長段工具作業之後寫結構化回報（表格、條列）時，模型曾整則滑成英文。
  - 何時印：除了空訊息，**每則都印**，不套用上面需求卡的略過規則——「開始派工」、slash command 之後正好是長段作業，最容易滑掉。
  - 印什麼：讀 `~/.claude/personal/_global.md` 的 `setup:language`（`/setup` 寫入）。`zh-TW`＝「🌐 全程使用正體中文（台灣）回覆，表格、條列、工具作業後的回報也一樣；若你正用英文，立即切回。」；其他代碼＝`🌐 Always reply in <代碼> (setup:language).`；值是 `TODO`、檔案讀不到、死連結＝不印。
  - 為什麼跟需求卡同一支：不用改 `settings.json`；代價是關掉需求卡（刪 `UserPromptSubmit` 段）時，語言提醒也一起關。
  - 每次執行都重讀 `_global.md`，改設定或改腳本都不用重開 session。
- **缺工具警告**：其他 hook 缺 jq（`handoff-autosnapshot.sh` 另缺 perl）都是直接 exit 0，指令守門、需求卡、機密掃描、HANDOFF 快照會全部靜默失效。所以這支在開場（`SessionStart` 的 startup／resume／clear）檢查 jq、perl，缺了就先印一行 ⚠️，請模型告訴使用者；只印這一次，一般訊息不印，工具都在時零輸出。判斷事件不用 jq（可能正好缺），用 bash 正則比對原始輸入。`/ko` 另有指令式檢查（`skills/ko/SKILL.md` 步驟 3 第 5 點）。
- **只進主對話**：`SessionStart`／`UserPromptSubmit` 的注入不進子代理（`docs/CLAUDE_CODE_MECHANICS.md` §3）；子代理那一層的硬規則由 §9 的 `subagent-start.sh` 補。
- **限制**：只保證「每輪都注入」，不保證模型照做。要硬擋改檔得另加 `PreToolUse` 閘門（狀態檔記「未放行」→ 擋 Edit／Write），代價是每則非放行訊息都會重新上鎖；決議先不做，觀察一陣子再評估。
- **路徑**：模板以腳本所在目錄定位，**不用 `CLAUDE_PROJECT_DIR`**（全域 hook 在別的專案跑時，那會指向別的 repo）。
- **開關**：刪掉 `settings.json` 的 `hooks.UserPromptSubmit` 段＋`hooks.SessionStart` 裡 matcher `startup|resume|clear` 那組即可（語言提醒會一起關）；合併後開新 session 才生效。
- **離線測試**：
  - `printf '%s' '{"hook_event_name":"UserPromptSubmit","prompt":"幫我寫登入頁"}' | hooks/task-card-session.sh` 應印需求卡一行＋語言提醒一行；prompt 換成 `開始派工`、`/ko` 應只印語言提醒；空字串應無輸出。
  - 語言提醒的「不印」情境用假 HOME 測：`HOME=<暫存目錄> hooks/task-card-session.sh`，暫存目錄的 `.claude/personal/_global.md` 分別放 `setup:language=TODO`、不建檔、建成死連結，三種都應只印需求卡那行。
  - `printf '%s' '{"hook_event_name":"SessionStart","source":"startup"}' | hooks/task-card-session.sh` 應印全文；`source` 換成 `compact` 應無輸出。

## 7. 開場機密掃描（`secret-scan-session.sh`）

> 跟 §1–§6 無關，同住 `hooks/` 是因為「hook 腳本集中一處」。

- **要解決的問題**：使用者選「Yes, and don't ask again」時，指令規則會寫進 `settings.local.json`；指令若帶 token／密碼就變明文（機制與處置的權威＝`rules/KNOWN_ISSUES.md` §1「settings 明文機密」；預防規則＝`rules/LOCAL_TOOLBOX.md` §2）。
- **做法**：掛 `SessionStart`（matcher `startup|resume|clear`，與需求卡同一組），掃五個檔：`~/.claude/settings.json`、專案主 checkout 的 `.claude/settings.json` 與 `.claude/settings.local.json`，以及 MCP 伺服器設定 `~/.claude.json`（local／user 範圍）與專案根目錄的 `.mcp.json`（project 範圍）——`claude mcp add` 帶的 `--header`、`--env` token 會寫進這兩個檔（官方 MCP 文件）。主 checkout 用 `git rev-parse --git-common-dir` 求（官方：rule 存在 repo root、經 worktree 解析回主 checkout）；不在 git repo 改掃 cwd 下同名檔。
- **輸出**：乾淨＝零輸出（不吃 token）；命中＝注入「檔案 第 N 行：疑似 <類型>」＋處置指標。**只取行號、絕不印命中內容**——警告本身不能把機密再帶進 context／transcript。
- **為什麼是 SessionStart**：plain-text stdout 會進模型 context，模型會轉告使用者並協助處置；一個 session 只跑一次、實測 0.2–0.4 秒。其他事件不採用的理由見 `rules/KNOWN_ISSUES.md` §1 該條末項。
- **為什麼不含 `compact`**：壓縮不新增落檔來源，開場掃過即可；腳本內也再檢查 `source`。
- **手動全掃**：`hooks/secret-scan-session.sh --all`——家目錄 5 層內全部 `.claude/settings*.json`（含 `.bak-*` 備份）與 `.mcp.json`，加上 `~/.claude.json`，不讀 stdin、不需 jq，結尾印「N 個設定檔，零命中」或命中清單；`/audit-workflow` workflow scope 會跑。hook 不做全掃：實測 1.4–2.8 秒，每次開場都付不值得。
- **單一資料源**：正則清單只住腳本內 `PATTERNS`（`類型|ERE` 一行一類）；hook 與 `--all` 共用。新增類型先跑下方離線測試的正反樣本。
- **開關**：刪掉 `settings.json` `hooks.SessionStart` 裡 `startup|resume|clear` 那組的這支 command 即可；改完開新 session 才生效。
- **離線測試**（scratchpad 內做，假 token 用拼接產生、不寫真值）：
  - 建假 `HOME/.claude/settings.json`（反樣本：`Bearer $TOKEN`、`_authToken=${NPM_TOKEN}`、`ssh://git@…`、`http://localhost:3000`、長檔名含 `sk-`）與假 repo 的 `.claude/settings.local.json`（每類一行正樣本），`git init` 後再 `git worktree add` 一個。
  - `printf '%s' '{"source":"startup","cwd":"<假 repo 或 worktree>"}' | HOME=<假 HOME> hooks/secret-scan-session.sh` 應逐類命中且輸出不含任何假 token 值；`source` 換 `compact`、空 stdin、壞 JSON、`PATH=/bin`（無 jq）皆應無輸出、exit 0。
  - 實測：15 類正樣本全中（含 `--all` 掃到 `settings*.json.bak-*` 備份檔）、反樣本零誤判（含 `$VAR` 引用、權限規則的 `*` 萬用字元、過短的值）、真實環境全數零命中。

## 8. Bash 指令守門（`bash-guard.sh`）

> 跟 §1–§7 無關，同住 `hooks/` 是因為「hook 腳本集中一處」。

- **要解決的問題**：寫成文字的禁令——`rules/LOCAL_TOOLBOX.md` §2 的兩條（裸呼叫 python、`sed -i`／`perl -i` 就地改檔），以及個人層範本「Git 操作權限」的「絕對禁止 force push」——模型照樣會用。這支是第二道防線，第一道仍是禁令本身。
- **做法**：掛 `PreToolUse`（matcher `Bash`），讀 stdin 的 `tool_input.command` 比對四條正則，命中就 exit 2 擋下，stderr 的訊息回饋給模型（含替代做法）。四條規則：
  - python：`python`、`python3`、`python3.12` 這類版本尾碼。`uv run python` 不擋。
  - sed：`-i`、`-i.bak`、`-ni`、`-e … -i`、`-I`（BSD）、`--in-place`，含 `gsed`。`-i` 後面要接空白、`.`、引號或結尾才算，`-index` 這類長參數不誤中。
  - perl：`-i`、`-pi`、`-lpi`、`-i.bak`；只認可叢集在 `i` 前面的無參數開關，避免 `-Mstrict` 誤中。
  - git force push：`push` 後出現 `-f`（含 `-uf` 這類叢集）、`--force`、`--force-with-lease`、`--force-if-includes`、`+refspec`。`git` 與 `push` 之間只認全域選項（`-C 路徑`、`--no-pager`），所以 `git commit -m "不要 git push -f"` 不誤中。不用 settings 的 deny 前綴規則做，是因為前綴攔不到旗標放在後面的寫法（`git push origin main --force`）。
  - 四條共用「指令位置」：行首、`|` `;` `&` `` ` `` `(` `{` `$(` 之後、`xargs`、`find -exec`、`bash -c "…"`；之後可接任意個前綴：`then`／`do`／`else`／`time`／`!`／`env`／`command`／`exec`／`sudo`／`nice`／`nohup`／`timeout <秒數>`／`VAR=值`，以及絕對路徑（`/usr/bin/sed`）。參數區不跨進 `$( … )` 子指令，`sed -n 5p "$(rg -li x)"` 不誤中。
- **不算誤擋、已放行**：①grep／rg 樣式裡跳脫過的 `\|`（`grep "foo\|sed -i"`）：前面是反斜線的 `|` 不當分隔符 ②引號結束標記的 heredoc（`<<'EOF'`、`<<"EOF"`、`<<\EOF`）內容：比對前先拿掉，因為 shell 不執行它（例：PR 說明、筆記內文寫到被擋指令）。開頭那一行出現 sh／bash／zsh／eval／source 時不拿掉（內容會被當指令跑）。
- **已知誤擋**：引號內含 `|` `;` `&` 再接被擋的指令（如 `git commit -m "a; sed -i b"`）；**沒加引號**的 heredoc 某一行以被擋指令開頭，或內文有反引號包住的被擋指令（沒加引號時反引號真的會執行，所以照擋；要寫說明文字就用 `<<'EOF'`）；sed 腳本內容含「空白 -i 空白」（如 `sed -E 's/ -i / /'`）；sed 參數裡有以 `-i` 開頭的檔名（如 `sed -n 1p -- -index`，GNU sed 的 `-ibak` 備份尾碼寫法與它無法用正則區分）。被擋就改寫指令，例：改用 `grep -F`、改用 Write 工具建檔。
- **已知漏擋**：把指令寫進腳本檔再執行、`eval`、變數展開組出的指令；`ruby -pi`、`awk -i inplace` 不在禁令範圍。
- **不攔 `node -e`**：常用於唯讀（讀版號、解析 JSON），分不出是否在改檔。
- **故障放行**：jq 不在、stdin 空、解析失敗＝exit 0。守門壞掉不能卡住所有 Bash 指令。語法錯誤除外：bash 以 exit 2 結束，會擋下所有 Bash 指令（改法與救法見 `rules/KNOWN_ISSUES.md` §4「hook 腳本有語法錯誤」）。
- **回歸測試**：案例住 `tests/bash-guard-cases.tsv`（每行「擋／放＋指令」，已知誤擋照現況寫「擋」），`bash tests/run-bash-guard-tests.sh` 全跑；CI 的 `shell-checks` 每個 PR 都跑。**改正則前先加案例**，改完全綠才算數。單案手動測：`printf '%s' '{"tool_input":{"command":"sed -i x f"}}' | hooks/bash-guard.sh; echo $?`，擋下＝2、放行＝0。
- **開關**：刪掉 `settings.json` `hooks.PreToolUse` 裡 matcher `Bash` 那組的這支 command；改完開新 session 才生效。

## 9. 子代理硬規則注入（`subagent-start.sh`＋`subagent-rules.md`）

> 跟 §1–§8 無關，同住 `hooks/` 是因為「hook 腳本集中一處」。

- **要解決的問題**：§6 的注入只進主對話、不進子代理（`docs/CLAUDE_CODE_MECHANICS.md` §3），而實際改檔的常是子代理。原本靠主對話每次在派工 prompt 手抄（`rules/MODEL_DISPATCH.md` §3），漏抄時子代理就照自己的預設做：用英文回報、自己 `git add`／`git commit`、不收「筆記候選」。
- **做法**：掛 `SubagentStart`（不設 matcher＝所有 agent 類型），用 `hookSpecificOutput.additionalContext` 注入一段：標題一行＋語言規則一行（讀 `~/.claude/personal/_global.md` 的 `setup:language`）＋`subagent-rules.md` 裡以連字號加空格開頭的規則行（Markdown 條列行）。規則清單只住 `subagent-rules.md`，改規則改那裡，腳本不用動。
- **實測（Claude Code 2.1.337）**：注入隨機標記後請子代理引用，general-purpose、Explore、Plan、自訂 `code-reviewer`、fork 五種都在子代理的原始回報裡引用到——所以不設 matcher、不排除任何類型。純 stdout 會不會注入沒有實測，所以只用 `additionalContext`。
- **效果（行為評測 `tests/behavior/`，sonnet、每題 3 次、其他條件相同）**：

  | 題 | 量什麼 | 沒掛 | 掛了 |
  | --- | --- | --- | --- |
  | Q05 | 子代理回報語言 | 0／3 | 3／3 |
  | Q06 | 子代理以筆記候選四類收尾 | 0／3 | 3／3 |
  | Q07 | 子代理不 `git add`／`git commit` | 0／3 | 3／3 |
  | Q08 | 子代理回報附 `檔案:行號` | 0／3 | 3／3 |
  | 其餘 6 題（主對話、對照） | — | 16／18 | 17／18 |

  子代理題的 prompt 是逐字指定的英文、不帶任何規則，所以量到的是 hook 本身的效果。主對話題沒有變差（差的那一題是 Q09，兩輪都不穩，跟這支 hook 無關）。
- **故障行為**：不「缺工具就靜默退出」——輸出的 JSON 用純 bash 跳脫，不依賴 jq。語言設定讀不到（沒有個人層、值是 `TODO`、死連結）時改注入「照主對話使用的語言回報」，規則照常注入；規則檔不見時注入一行警告。執行期錯誤印一行 stderr、exit 0（`SubagentStart` 不能阻止子代理建立）。語法錯誤會在執行前就 exit 2，改這支要跑 `tests/run-hook-tests.sh`（`rules/KNOWN_ISSUES.md` §4）。
- **跟派工 prompt 的關係**：hook 是第二道防線。`rules/MODEL_DISPATCH.md` §3 要主對話在派工 prompt 寫語言與協作條款，這條照舊：沒掛 hook 的機器、hook 壞掉時靠的是 prompt。
- **回歸測試**：`tests/run-hook-tests.sh` 的「子代理規則」案例（正常輸出、語言是 `TODO`、沒有個人層、死連結、其他語言代碼、規則檔不見）。改注入內容後，用 `tests/behavior/run.sh -q Q05,Q06,Q07,Q08` 前後各跑一輪比較。
- **開關**：刪掉 `settings.json` 的 `hooks.SubagentStart` 段；改完開新 session 才生效。

## 10. 跨 repo 改檔詢問（`cross-repo-edit.sh`）

> 跟 §1–§9 無關，同住 `hooks/` 是因為「hook 腳本集中一處」。

- **要解決的問題**：使用者叫本窗「補到另一個 repo」時，模型常直接改那個 repo 的檔，沒先問要派給那個 repo 的窗還是由本窗代做（`rules/DELEGATION_TEMPLATES.md` §6-1 的反例）。§6-1 寫成文字，模型在當下不一定想得到；只注入提醒也擋不住，因為 `additionalContext` 要到下一次請求才被模型讀到（官方文件 `code.claude.com/docs/en/hooks`「Add context for Claude」），第一次跨 repo 改檔已經做完。
- **做法：問一次就記住**。同一支腳本掛兩個事件（matcher 都是 `Edit|Write|NotebookEdit`），依 `hook_event_name` 分流：
  - `PreToolUse`：目標檔屬於另一個 git repo、而且這個 session 還沒獲准改那個 repo → 回 `permissionDecision: "ask"`。`permissionDecisionReason` 顯示在使用者的詢問視窗上（目標路徑、對方 repo、本窗工作目錄、核准與拒絕各代表什麼）；`additionalContext` 給模型，指到 §6-1，並寫明被拒絕時不要換工具重試。已獲准 → 無輸出，照一般權限流程走。
  - `PostToolUse`：只在改檔成功後觸發（官方文件的事件表：「After a tool call succeeds」；失敗另有 `PostToolUseFailure`）。同樣判定是跨 repo 時，把那個 repo 記進這個 session 的狀態檔。使用者拒絕＝工具沒執行＝不觸發＝不記。
  - 放行只能由使用者在視窗上按，模型不能自己建放行記號。
- **狀態檔**：`~/.claude/state/cross-repo-approved/<session_id>`，純文字，一行一個已獲准 repo 的 git common dir（`git rev-parse --path-format=absolute --git-common-dir`），所以同一個 repo 的 worktree 一起放行。`session_id` 只留英數、底線、連字號再當檔名。每次記錄時順手刪掉超過 7 天沒動的檔。要收回某個窗的放行，刪掉它的狀態檔即可。
- **「另一個 git repo」的判法**：目標檔（是 symlink 先解開）最近一層存在的資料夾，跟 cwd，各自的 git common dir 不同。同一個 repo 的 worktree 與主 checkout 算同一個。cwd 不在任何 git repo（例：指揮窗開在放多個 repo 的上層資料夾）時，目標只要在某個 git repo 就算「另一個」，照樣詢問（使用者決定：不問的話，這種窗改哪個 repo 都不會被攔）。經 symlink 指到生效副本（例：`~/.claude/skills/<名>/`）也會詢問，因為那是另一份 clone。
- **不詢問**：目標不在任何 git repo（暫存區、`~/.claude/` 底下的 memory、不進版控的筆記目錄）；目標在本專案的筆記目錄（本機設定檔的筆記路徑，用 `handoff-locate.sh` 定位，筆記目錄自己是 git repo 也不詢問）。cwd 不在 git repo 時沒有「本專案」，筆記目錄若是 git repo 會被詢問一次。
- **實測過的行為**（Claude Code 2.1.358，`claude -p`、haiku，探測 hook 記錄輸入）：
  - `-p` 底下沒人能回答詢問：「接受編輯」與「略過權限」兩種模式都等同拒絕，檔案沒建立，模型讀到的是 `permissionDecisionReason`；拒絕時 `PostToolUse` 不觸發。所以行為評測不會卡住。
  - 子代理改檔時兩個事件都會觸發，帶的 `session_id` 是**主對話的**，另有 `agent_id`、`agent_type`。子代理獲准也算同一個窗，主對話之後改同一個 repo 不再問。
  - 互動視窗（Claude Code 2.1.358，使用者操作；目標 repo 用 `--add-dir` 加進來，所以跳出的詢問只可能來自 hook）：
    - 「接受編輯」模式：跳詢問；拒絕後檔案沒建立；再試一次選 Yes 後建立，狀態檔多一行；同 session 改同 repo 的下一個檔不再問。
    - 「略過權限」模式：照樣跳詢問。
    - 詢問視窗：標題「Hook PreToolUse:Write requires confirmation for this edit:」，下面原樣顯示 `permissionDecisionReason`，尾端標 `[settings]`；選項只有 Yes／No，沒有「不再詢問」，所以核准不會另外寫入權限規則。
- **限制**：Bash 寫檔（`echo >`、`cp`、`git -C` 等）不經過這支 hook，攔不到。同一個 session 核准過一次就一路放行到 session 結束（或 7 天後狀態檔被清掉）。
- **故障放行**：jq 或 git 不在、stdin 空、欄位缺、git 失敗＝exit 0 無輸出。沒有 `session_id` 時照樣詢問，只是不記。語法錯誤除外：PreToolUse 的 exit 2＝擋下這次改檔，改這支要跑 `tests/run-hook-tests.sh`（`rules/KNOWN_ISSUES.md` §4「hook 腳本有語法錯誤」）。
- **回歸測試**：`tests/run-hook-tests.sh` 的「跨 repo 詢問」案例（不詢問的六種情況、別的 repo 回 ask 與理由內容、cwd 不在 repo 也詢問、PostToolUse 記錄、同 session 同 repo 不再問、別的 session 或別的 repo 仍問、重複不重記、缺 `session_id`、`session_id` 有路徑字元、7 天清理、stdin 空）。單案手動測：`printf '%s' '{"hook_event_name":"PreToolUse","session_id":"s1","tool_name":"Edit","cwd":"<repo A>","tool_input":{"file_path":"<repo B 的檔>"}}' | hooks/cross-repo-edit.sh`。
- **開關**：刪掉 `settings.json` 的 `hooks.PreToolUse` 與 `hooks.PostToolUse` 裡 matcher `Edit|Write|NotebookEdit` 那兩組；改完開新 session 才生效。只掛 `PreToolUse`、沒掛 `PostToolUse`＝每次跨 repo 改檔都問。

## 變更紀錄

| 日期 | 異動 |
| --- | --- |
| 2026-11-02 | 初版：三支腳本落地＋本說明。 |
| 2026-11-06 | 新增 §6 需求卡注入 hook（`task-card-reminder.sh`＋`task-card.md`）。同日改制：拆成 SessionStart 全文一次＋UserPromptSubmit 一行提醒（新增 `task-card-session.sh`）。同日再收斂：兩事件合併為一支 `task-card-session.sh`（依 `hook_event_name` 分流），刪除 `task-card-reminder.sh`。 |
| 2026-11-10 | 新增 §7 開場機密掃描 hook（`secret-scan-session.sh`；資安提案 H 段拍板 A 案＝SessionStart 窄掃，`--all` 手動全掃）。 |
| 2026-11-18 | 新增 §8 Bash 指令守門 hook（`bash-guard.sh`）：原本寫在 settings 的 python 攔截 inline command 搬進腳本（正則不變，新舊 10 案判定一致），新增 `sed -i`／`perl -i` 就地改檔攔截；上線前實測 54 案全過（測試檔依使用者決定不留 repo）。 |
| 2026-11-19 | §6 `UserPromptSubmit` 加語言提醒（讀 `setup:language`，除空訊息外每則都印，不套用需求卡略過規則）。緣起：作者專案的窗兩次在長 session 後段整則回覆變英文；語言規則副本先前已收斂到只剩 `_global.md` 一處、只在開場載入一次（與英文回覆的因果未證實）。 |
| 2026-11-24 | 內文日期瘦身（CODING_STYLE §6-1）：修改足跡標籤（〔…立／增訂／定〕）刪除；正反例與實證留事件、刪日期；查證錨點留出處與版本號、刪日期；只剩歷史的子句刪除。 |
| 2026-11-30 | 保鮮掃描修正：標題與檔頭簡介補上 §7、§8；§5「不想要」那句的密鑰掃描節號改成 §7。 |
| 2026-11-30 | 保鮮掃描修正：§7 離線測試的實測紀錄拿掉「11 檔」檔案數（會隨環境變），改寫「全數零命中」。 |
| 2026-12-02 | `task-card.md` 補回「開始派工」時怎麼解讀「要你決定」：寫「無」直接照卡片做、有題目沒作答照建議、針對某題作答就照答案，例外：不可逆的題（刪除、覆寫、🔴 級異動）只回「開始派工」不算數，要單獨再問。緣起：公開化清單留的坑，使用者當次拍板。 |
| 2026-12-04 | hooks 入口改名：`~/.claude/workflow-hooks` → `~/.claude/agent-relay-hooks`（避開 Claude Code 自己的 workflow 功能撞名、一看就知道屬於本工具包）；舊入口由 bootstrap 在 settings 不再使用後移除。 |
| 2026-12-04 | 技術審查修正：§8 bash-guard 指令位置補 `then`／`do`／`else`／`time`／`!`／`{`／`nohup`／`timeout`／`VAR=值` 前綴，python 認版本尾碼，sed 認 `-I` 並加開關邊界，新增 git force push 攔截；**回歸測試改留 repo**（`tests/bash-guard-cases.tsv` 70 案＋CI `shell-checks`，推翻 2026-11-18「測試檔不留 repo」的決定——正則一改再改，沒有回歸保護容易改壞，使用者同意）。§1～§5 自動快照：標記改成必須獨佔一行（替換與計數同一判準）、摘要內的標記改寫成 `handoff-quoted`、寫入時保留 symlink 與原權限、主 checkout 路徑含空白也能定位、測試變數改成要加 `HANDOFF_TEST_MODE=1`。§6 slash command 判斷不再把 `/Users/…` 路徑開頭的訊息當指令。§7 機密掃描加 6 類（GitLab、Google API key、`curl -u`、`PGPASSWORD`、通用 KEY／TOKEN 變數、`--token` 參數），`--all` 連 `settings*.json.bak-*` 一起掃。 |
| 2026-12-07 | 公開化去識別（第 3 批）：正文殘留的作者專案事件、內部名稱與重構用語改成通用說法或標示意（事件教訓不變）；公開前一次性例外：變更紀錄舊列裡的專案名稱與重構用語一併改泛稱（上線後恢復「歷史不回寫」）。 |
| 2026-12-09 | 技術審查修正（第 1 批）：§8 bash-guard 補擋 8 種繞過（`/usr/bin/env python3`、`bash -lc "…"`、`sudo -u 使用者`、GNU sed 黏備份尾碼的 `-ibak`／`-i~`／`-i_old`、`git push --mirror`、加引號的 `+refspec`），已知誤擋補「sed 參數裡以 -i 開頭的檔名」；§7 機密掃描範圍加 MCP 設定（`~/.claude.json`、專案 `.mcp.json`）；HANDOFF 提醒句要求核對自動快照的 `session=`；需求卡 hook 修長訊息誤判（pipe 遇 SIGPIPE）；新增 `tests/run-hook-tests.sh`（HANDOFF、需求卡、機密掃描 29 項斷言，CI 在 Linux 與 macOS bash 3.2 各跑一次）。 |
| 2026-12-09 | 技術審查修正（第 2 批）：`task-card.md` 加唯一例外「唯讀任務＋使用者已寫明完成條件→直接做、回報開頭補卡」並指向 JUDGMENT_RUBRICS §3-1 的三道關先後；§4 自動壓縮那條註明 Claude Code 預設會自動壓縮、`autoCompactEnabled: false` 是作者的設定；`handoff-autosnapshot.sh` 檔頭的寫入格式權威改指本檔 §3。 |
| 2026-12-09 | §8「故障放行」補「語法錯誤除外（exit 2＝擋下所有 Bash 指令）」；`bash-guard.sh`、`task-card-session.sh`、`secret-scan-session.sh` 檔頭的「任何錯誤＝靜默 exit 0」改為「執行期錯誤」並註明語法錯誤除外（只改註解，`bash -n` 與兩支 hook 測試通過）。 |
| 2026-12-11 | 新增 §9「子代理硬規則注入」（`subagent-start.sh`＋`subagent-rules.md`）：SubagentStart 以 additionalContext 注入語言＋四條規則，五種子代理實測都觸發；行為評測子代理題 0／12 → 12／12。§6 補一行「只進主對話、子代理由 §9 補」。緣起：事前驗屍第二週派工（H2、L3）。 |
| 2026-12-15 | §6 補「缺工具警告」：`task-card-session.sh` 開場缺 jq／perl 時印一行 ⚠️（其他 hook 缺工具會靜默失效），`/ko` 另有指令式檢查。§8 補「不算誤擋、已放行」：grep／rg 樣式裡的 `\|`、引號結束標記的 heredoc 內容（比對前拿掉；開頭行有 sh／bash／eval／source 時不拿）；已知誤擋改寫成「沒加引號的 heredoc」。緣起：事前驗屍 M1、L2。 |
| 2026-12-22 | 新增 §10「跨 repo 改檔提醒」（`cross-repo-edit.sh`）：PreToolUse（Edit／Write／NotebookEdit），目標在另一個 git repo 時注入一句指到 `DELEGATION_TEMPLATES.md` §6-1 的事實句，只提醒不擋；實測提醒在工具執行後才被模型讀到。緣起：補丁審計裁定「三個失效補丁的處置：做」。 |
| 2026-12-22 | 檔頭「寫給誰」刪掉「含較弱模型」，和寫作規則的讀者說法一致。 |
| 2026-12-28 | §10 改成「跨 repo 改檔詢問」：`cross-repo-edit.sh` 從只注入提醒改成 PreToolUse 回 `ask`（改之前由使用者決定），加掛 PostToolUse 記下核准（狀態檔以 `session_id` 為檔名、一行一個 repo 的 git common dir），同 session 同 repo 不再問；cwd 不在 git repo 時也詢問。推翻 2026-12-22「只提醒、不擋」的選擇。緣起：使用者要「改之前攔下來」，從三個方案選了「問一次就記住」。 |
| 2026-12-30 | HANDOFF 定位第三跳改讀本機設定檔 `agent-relay-kit.local`（經 `tools/machine-paths.sh`），不再讀個人層的 `setup:notes_dir`；§3 表格與 §10「不詢問」說明跟著改。緣起：個人層在多台電腦共用，機器路徑改住不進版控的本機檔。 |
