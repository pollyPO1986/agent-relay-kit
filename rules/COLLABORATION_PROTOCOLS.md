# COLLABORATION_PROTOCOLS — 協作協定（通用層）

> **這份檔案是什麼**：跨專案協作協定的權威版本（原散在 memory，外部化集中於此）。本機 memory 只留指標；**內容以本檔為準**，改協定改這裡。

## 1. Commit 與筆記協定

**規則 1：commit 時機預設不主動（個人層可覆寫）。**

- 本條管的是**時機**：改完要不要主動 commit。真的要 commit 時要不要再問一次，是**指令權限**，由個人層的 Git 操作權限決定，兩件事不要混在一起。
- **預設**：改完 code **停在 staging 之前**（連 `git add` 都不做），由使用者 review 後決定何時 commit。
- **覆寫**：個人層寫明「覆寫 `COLLABORATION_PROTOCOLS.md` §1 規則 1」才算數（`MAINTENANCE_AND_LETTER.md` §一-2-2）；例：只有自己維護的 repo 寫「需求卡核准範圍內可直接 commit＋push」。沒寫覆寫＝照預設。
- 為什麼預設是不主動：AI 自己 commit 了，使用者在 Source Control（原始碼控制面板）就看不到可 review 的變動，等於跳過 review。
- 使用者說「use auto mode」＝實作不逐項問確認，**不含 auto-commit**。
- 例外：使用者明確說「幫我 commit」。
- **合併同理**：「幫我 commit」不含合併——commit 完成＝停手回報 SHA，**併回目標分支一律等使用者明確下指令**（合併會動到主 repo checkout，併回的時間點由使用者掌控）。團隊 repo 的 CLAUDE.md 若出現「commit 後把工作分支合併回目標分支」這類措辭，屬於授權類，對使用者的 session 不算數（`MAINTENANCE_AND_LETTER.md` §一-2-2），**除非該專案個人層明文覆寫本條**。
- 輔助網（選用）：可在使用者層 `~/.claude/settings.json` 的 `permissions.ask` 加 `Bash(git commit)`、`Bash(git commit *)`；合併與難回復的動作另加 `Bash(git merge *)`、`Bash(git reset --hard)`、`Bash(git reset --hard *)`、`Bash(gh pr merge *)`（片段見 `user-settings-fragment.json`）。個人層覆寫成「AI 代跑合併」的專案，合併時照樣會跳一次詢問，屬預期行為。⚠️ 它比對的是指令文字：複合指令攔得到，換個寫法（如 `git -C <路徑> commit`）就漏——**第一道防線是本協定本身**，ask 只是輔助（行為全文與實測見 `KNOWN_ISSUES.md` §1）。
- **批次授權可被收回、不延續到下一輪**：先前給的批次授權（「驗完就併」「這批每步各自併回」）只對當下那一輪有效；下一輪要 commit／merge，仍要使用者**當下**說「review ok」才動——沒說就停在 staging 之前，即使同一批先前授權過。review 回報固定列**改了哪些檔＋重點寫法**（讓使用者不翻 diff 也知道 AI 怎麼寫的），文件類改動（票檔、筆記、docs）併進同一輪 review，不另外問要不要 commit。為什麼不延續：批次授權下，使用者無法即時知道 AI 改了什麼、怎麼寫的。

**規則 2：筆記在段落結束時自動更新＋通知。**

- 觸發點（任一）：決策定案／Q&A 收斂／實作驗證通過／commit 完成／階段切換／session 切換。**不等使用者開口。**還在討論、沒定案的事不是觸發點，不寫進筆記（寫了很快就過期）。
- **更新完整性（同步掃描）**：寫完筆記後，用本次任務關鍵字（任務名／檔名／commit hash／議題詞）grep 整個筆記目錄 → 列出所有提及處 → 逐處標「已同步／標過期／不相關」→ 回報附核銷表。連帶更新靠清單不靠回憶。
- **狀態單源**：進度狀態（✅／🟢／🔒／待 merge／未 commit…）只住該專案 profile 契約第 2 欄的「狀態權威檔」（`rules/NOTES_ARCHITECTURE.md` §2）；**單一居所：一個項目同一時間只住一檔**。其他筆記檔不自帶狀態快照、寫「狀態見待辦檔」即可，衝突一律以狀態權威檔為準。例外：point-in-time（點時）快照（換窗 summary、主檔現況總覽）必標日期，過期可容忍。
- 更新後 terminal 輸出一行明確訊息：「📝 已更新筆記 → <簡述>」。
- 實作收尾固定句型：「✏️ 已修改 N 個檔案（清單），請 review 後告訴我何時 commit」。
- 通知：走 Claude Code 內建自動偵測、不硬指定通知管道（細節見 `KNOWN_ISSUES.md` §2）。通知只補「使用者不在螢幕前」的缺口，**筆記更新本身仍是模型的責任**。
- 筆記放哪：這台電腦的本機設定檔記的 `notes_dir.<專案名>`（由 `/setup` 填；權威見 `rules/NOTES_ARCHITECTURE.md` §2-1）；筆記架構＝`rules/NOTES_ARCHITECTURE.md`。
- 誰寫筆記、subagent 回報的「筆記候選」段：見 `MODEL_DISPATCH.md` §1；一個 session 的完整寫入時機（開工→工作中→收尾）與「觸發→目的地」對照表：見 `SESSION_LOOP.md`。

## 2. 筆記壓縮儀式（長期維護循環）

主檔封頂約 500 行；「越記越長」不是壞，「未分層＋未壓縮＋未指引 AI 怎麼讀」才是壞。

- **觸發**：大階段完成的天然切點（event-driven，不排時間）。主檔變厚時**主動提醒使用者**該做儀式（建議換 session 做）。
- **動作**：照該專案 profile 契約第 6 欄「收尾歸檔動作」（`rules/NOTES_ARCHITECTURE.md` §2）；各 profile 的歸檔方式不同，本節不寫死。
- **取捨**：留 institutional knowledge（組織知識資產）＝演進過程、踩坑經驗、決策判準；可砍＝step-by-step 驗證紀錄（git log 可查）、已過時的「等 X」狀態、與現況衝突的中間態。
- **檔名判準**：權威定案文件用 `UPPER_SNAKE_CASE.md`；會增生的流水帳／列管清單用 `kebab-case.md`（memory 目錄的 lowercase snake 是 memory 系統自己的慣例，分開看）。

## 3. 換窗（session handoff）：`HANDOFF.md` 固定格式與存放

**入口**：新 session 打 `/ko`（使用者層 skill，母本 `agent-relay-kit/skills/ko/`）——讀 `HANDOFF.md` → 讀它「必讀」清單指名的檔 → 回報「開工摘要」→ 停下等指示。`/ko` 不問任何問題；找不到個人層或 `HANDOFF.md` 就明說缺哪個、建議打 `/setup`、停下。

**存放**：`<筆記目錄>/HANDOFF.md`，所有筆記 profile 位置相同（筆記目錄路徑記在這台電腦的本機設定檔，由 `/setup` 填；權威見 `rules/NOTES_ARCHITECTURE.md` §2-1）。**唯一存放位置**——不散存其他制度檔或筆記主檔；INDEX 等主檔只留一行指標。

**格式**：照範本 `templates/HANDOFF.template.md` 建（`/setup` 會自動建）。標記行（`handoff:stamp`／`manual`／`todo`／`auto`）是給 `/ko` 數行數與 hook 定位用的，不可刪。

**硬規則**：

- **人工段 ≤ 40 行**（`handoff:manual` 兩標記之間、不含空行；數法＝`awk '/<!-- handoff:manual:start -->/{f=1;next} /<!-- handoff:manual:end -->/{f=0} f&&NF' HANDOFF.md | wc -l`）。超過＝下一次 `/ko` 第一件事提議「照 profile 第 6 欄歸檔」或「換 profile」，不代做。不用 hook 擋寫入。
- **「待辦」段（有的話）未勾選 ≥ 20 條**＝換 profile 的訊號（同上，提議不代做）。
- **自動快照段不計行數、只留最新一份**；人工段永遠寫在它上面，弱模型先看到人寫的。
- **收尾時重寫**：覆蓋人工段、更新戳記；被擠出去的內容照 profile 契約第 6 欄處理（例：notes-lite 刪除、notes-topics 進 `history/`）。不留歷史堆疊——舊做法的換窗段就是因為一路堆疊，曾長到 222 行。
- **戳記＝多 session 安全網**：收尾寫入前先重讀檔頂戳記，`at=` 晚於自己開工時讀到的＝別的 session 寫過，停下列差異請使用者裁定、不覆蓋。（誰有權寫＝「落帳 session」，分工見 §5-1 第 6～7 條；本條只管戳記動作。）
- **開工前先實讀、再回報開工摘要**：固定三欄（現況、下一步、要注意的事），只取自 `HANDOFF.md`；其他必讀檔只列檔名與更新日期。理由：只貼半段換窗指令、沒實讀就開工，實際發生過。格式在 `skills/ko/SKILL.md` 步驟 4。
- 語言硬規則不寫在 HANDOFF，住全域個人層 `_global.md`（每個 session 都載入）。**專案層覆寫全域層**：兩層都寫到的事以 `~/.claude/personal/<專案名>.md` 為準。

**手貼換窗（無 `/ko` 時的退路）**：把 `HANDOFF.md` 人工段整段貼進新 session，第一句加「用 Read 實讀上面必讀清單的每個檔，回報開工摘要（現況、下一步、要注意的事）後才開工」。

## 4. 溝通語言協定

- 全程正體中文（台灣）；技術名詞保留英文。
- **技術名詞（無論中英文）第一次出現要「完整描述」**：給出**完整英文＋完整中文**（如 `API response envelope（API 回應封裝／信封）`），之後（跨段、跨回合）可用簡稱帶過。適用：商務／平台詞（enterprise managed settings）、抽象流程片語（graceful degrade、stampede protection）、比喻性英文（shadow traffic）、IDE 介面詞（Source Control panel）、框架「概念」（hydration mismatch）。**不確定就補完整中英。**
- **指定簡稱登記**（使用者拍板的慣用譯名，直接沿用）：`API response envelope`（API 回應封裝／信封）→ **API 信封**；專案知識與個人層的拆分架構 → **知識歸位拆分**（舊稱 C 形拆分；歷史文件沿用舊稱、不回寫），判準一句話：「希望同事的 AI 也遵守」→ 專案 repo 版控；「只屬於自己」→ 個人層。
- 可直接用英文：框架/library 名、API/method 名、路徑、CSS/HTML 語意、已多次出現的技術縮寫（SSR、SWR、TTL）。
- 派 subagent 的語言規則見 `MODEL_DISPATCH.md` §3（prompt 第一行前置，否則 agent 會講英文）。

## 5. Worktree 紀律

- **建立**：預設 `claude --worktree feature-X`；CLI 自動產生目錄 `.claude/worktrees/feature-X` 與分支 `worktree-feature-X`（`worktree-` 前綴是工具加的，**不是**使用者慣例，別去確認）。需手動代建時對齊工具輸出（分支帶前綴、目錄不帶）。
  ⚠️ **紅線**：目標分支與 `origin/master` 非同源時（例：整個重寫、另起全新 git 歷史的分支）**禁用 `claude --worktree`**（基底＝`origin/master`＝錯誤舊史），一律手動 `git worktree add .claude/worktrees/<名> -b worktree-<名> origin/<目標分支>`。
  建完先 `git log --oneline -1` 確認 tip 屬預期分支史（`claude --worktree` 的基底固定是 `origin/master`、不是主 repo 當下 checkout 的分支——曾在 worktree 做完重構才發現少了主線 2 顆 commit；基底非預期＝整個 worktree 作廢重來）。
- **新 worktree 起手序列（權威版，依序執行）**：
  1. `claude --worktree feature-X`（使用者執行；非同源時改手動 `git worktree add`，見上方紅線）。
  2. 在 agent-relay-kit 根目錄跑 `./bootstrap.sh <專案名> <主 repo 路徑>`（生效副本與開發副本分開時，一律在生效副本跑，見 `docs/SETUP.md`「維護者：生效副本與開發副本分開」）——把 CLI 生成的 settings 快照接回母本 symlink（非必需保險、整潔優化）。
  3. worktree 內跑該專案 `CLAUDE.md` 寫的 worktree 初始化指令（示意：`npm run init:worktree` 這類指令，常見內容是限定只能在 worktree 目錄執行、symlink 主 repo 的 `.env`、`npm install`）；node 類指令前置 `nvm use <版本>`，版本依該專案 `project-facts.md` 環境節。
  4. 新 session 打 `/ko`（含該專案個人層登記的 ko 例行檢查，例：`git fetch origin master` 對時＋merge-base 驗證）。
- **編輯路徑**：在 worktree 工作時，Edit／Write 的 file_path 一律指 worktree 目錄——「dev server 跑哪個目錄、就改哪個目錄的檔」；讀參考檔用主 repo 路徑沒關係。專案 `CLAUDE.md` 與 `docs/` 已入版控＝真檔隨 git 進每個 worktree，在 worktree 直接改。
  例外（個人層制度檔）：`.claude/project-rules/`、`.claude/settings.local.json` 是 gitignored 的 symlink（通用制度檔在 `~/.claude/agent-relay-rules/`，也是 symlink），要改就改母本路徑（Edit 工具拒寫 symlink）。
- **worktree 的 settings 複本**：CLI 建 worktree 時只生成**含 MCP 設定的最小快照**（不含 hooks／permissions），所以通知與 commit 攔截放使用者層；`bootstrap.sh` 會把快照換成指向母本的 symlink（建新 worktree 後重跑一次，整潔優化）。
- git stash 全 worktree 共享，避免 bare `git stash`／`pop`；要暫存改動優先用 WIP commit。
- **worktree 回收序列（合併回主 repo／milestone 收尾，依序執行）**：
  1. **前置驗證**（全過才動手）：`git -C <worktree> status --porcelain` 為空；分支已併入 master，或其 tip 是目標分支的祖先（`git merge-base --is-ancestor <分支> <目標分支>`，「已被吸收但沒併 master」的合法情形）——別因 `git branch -d` 不報錯就跳過查證。
  2. 清該 worktree `.claude/` 底下的 `*.bak-*`（bootstrap 換 symlink 留下的舊快照）；刪除前列清單給使用者過目。
  3. `git worktree remove <路徑>` → `git branch -d <worktree-分支>`。
  4. **收尾必驗**：`ls .claude/worktrees/` 確認資料夾真的消失＋`git worktree list`＋`git worktree prune -n`（無輸出＝登記乾淨）。
  ⚠️ **`git worktree remove` 不會刪非空目錄的殘骸**：個人層 symlink 與 `*.bak-*` 會讓目錄留存、git 登記卻已清空，變成 `list` 看不到、`prune` 也抓不到的**孤兒空殼**，只能靠 `ls` 發現（實例：兩個孤兒殘骸各只剩 1 個 symlink＋1 個 .bak，存活 3 週以上無人察覺）。
- **dev server 生命週期（使用者要看頁面時）**：
  - **起**：於該 worktree 以分離背景程序啟動，log／PID 落 `/tmp` 固定路徑：`nohup npm run dev > /tmp/<專案名>-dev.log 2>&1 & echo $! > /tmp/<專案名>-dev.pid`（前置 `nvm use <版本>`）。**固定用專案的預設 port**——使用者直接看預設網址，不用另外告知。
  - **單例**：起新的之前先查 pid 檔與預設 port，有舊程序先 kill——同一時間只跑一個 dev server（換 worktree 開發要重起、指向現行 worktree）。
  - **收工即殺**：使用者說「下班／收工／開發結束」、關閉或合併 worktree、產出換窗指令時，**主動** `kill $(cat /tmp/<專案名>-dev.pid)`、確認 port 釋放、刪 pid 檔。固定路徑的意義＝任何新 session 都找得到前人起的程序。
  - **使用者複查期間不關**：為驗畫面起的 dev／preview server **驗完保持運行**（截圖也留著），等使用者說 commit 或收工才收。派 subagent 驗畫面時派工單**明寫「禁止 pkill／不關 dev server」**，否則 agent 會順手殺掉。界線：收工＝上一條列的情況；「驗完了等使用者看」＝複查中，不算收工。❌ 反例：agent 驗完畫面回報「全數通過」順手 `pkill`，使用者要複查時得等重啟——使用者因此把「驗完不關」立為硬規則。

### 5-1. 多 session 並行協調

同一個 worktree（或同一個 master）同時有兩個以上 session 在做事時，**開工前**由後開工的那一方主動發起協調，
不要等撞到才處理。工具：`ListAgents` 找對方的 session 名稱，`SendMessage` 傳訊息；回覆一律請對方 `SendMessage` 回來。
（本節是協調**同一個 repo** 的兩個窗；要把工作交給**負責另一個 repo** 的窗＝`DELEGATION_TEMPLATES.md` §6。）

1. **宣告鎖檔**：列出自己要改的檔或資料夾，請對方不要碰；同時請對方回報它的範圍、是否同一個 worktree、會不會起 dev server。
   範圍有交集就先講好誰改，不要兩邊同時改同一支檔。中途要多改範圍外的檔，**先通知再動**。
2. **dev server 單例**：預設 port 只由一方起，另一方要用就共用，不另起（違反會互相殺掉或搶 port）。
3. **git 紀律**：
   - 只 `git add <明確路徑>`，禁 `-A`／`.`，禁 stash、checkout、reset（stash 全 worktree 共享，會吃到對方的改動）。
   - commit 前先通知對方。
   - ff 併回 master：後併的一方先 `git rebase origin/master`（或對方剛併的 SHA），併完互報 SHA。
4. **測試歸因**：跑全套測試遇到對方未提交改動造成的失敗，先問對方，不動對方的檔、不改它的測試。
5. 協調內容不必寫進筆記；但若某支檔「誰在改」會影響換窗，寫進該專案 `HANDOFF.md` 人工段的「現況」。
6. **筆記檔適用同一條（落帳 session）**：每個 sprint 的 `HANDOFF.md` 與 sprint 檔（依 profile：例 notes-topics＝`SPRINT_BACKLOG_TODO.md`＋本批 history 檔；notes-lite＝只有 `HANDOFF.md`）同一時間只有**一個**「落帳 session」有寫入權。開工協調時一併宣告誰落帳（預設＝先開工的一方），之後不換手；其他 session 不寫這些檔，改把「筆記候選」（四類定義見 `MODEL_DISPATCH.md` §1）用 `SendMessage` 傳給落帳 session，由它判斷後落帳。併行 worktree 二選一：共用一個 sprint 且只有一個 session 落帳，或各開 sprint（各自的 sprint 檔＋同一份 `HANDOFF.md` 仍只有一個落帳者）。
   - ✅ 正例：session B 做完子任務，訊息給落帳 session A：「筆記候選：定案＝無；踩坑＝無；狀態變更＝`<待辦項編號>` 完成（commit abc123）；新待辦＝無」→ A 寫進 sprint 檔，B 不碰筆記。
   - ❌ 反例：A、B 各自收尾時都重寫 `HANDOFF.md` 人工段，後寫的覆蓋先寫的，下一個 `/ko` 只看到一半現況。
7. **戳記安全網的角色分工**：落帳 session 收尾寫 `HANDOFF.md` 前重讀檔頂戳記（動作與判準見 §3 硬規則「戳記＝多 session 安全網」，本條不重抄）。非落帳 session 不得以「我也重讀了戳記、時間沒變」為由寫入——戳記是防漏網，不是寫入授權；寫入授權只來自第 6 條的落帳身分。

### 5-2. 使用者與 AI 在同一個 worktree 並行改檔

使用者手動改 code、同時把任務派給 AI 時適用（§5-1 是兩個 AI session 之間，本節是使用者與 AI 之間）。

1. **檔案分區**：AI 每批動工前先列出要碰的檔案清單；使用者避開清單內的檔，要動先說。AI 中途要多碰清單外的檔，同樣先說再動。
2. **改完才審**：使用者說「我改好了 <範圍>」，AI 才 review 那份；不審改到一半的。
3. **歸因靠 git**：AI 只知道自己改過哪些檔、哪幾行，`git diff` 裡其餘的視為使用者的。
   ⚠️ 同一支檔兩邊都改過時分不出逐行歸屬，只能整份一起 commit——所以第 1 條要守。
   Edit 時發現檔案在讀過之後被改過，一律重讀，不覆蓋。
4. **review 使用者的改動**：照該專案的 review checklist 審，有問題先回報；使用者確認後才 commit＋併回。
5. **commit 分開**：使用者的改動與 AI 的改動各自一顆。只 `git add <明確路徑>`，禁 `-A`／`.`、stash、checkout、reset。
6. **測試歸因**：全套測試有失敗時，標明失敗的檔屬於誰改的；不修使用者的檔、不改使用者的測試，回報給使用者決定。
7. **dev server**：依 §5「dev server 生命週期」，使用者複查期間不關。

## 6. 套件安裝紀律

**嚴禁主動 `npm install` 任何第三方套件**——即使「明顯有助於任務」。需要時提出建議＋依據（`npm view` 佐證維護狀態、版本、替代方案）讓使用者拍板，等明確授權才裝、且僅裝該次指定的套件。注意區分：**第三方腳本**（CDN 載入、不進 package.json，可直接用 @nuxt/scripts 類機制實作）vs **第三方套件**（進 package.json，須拍板）——把「載入腳本」誤判成「安裝套件」會過度保守，反過來則是越權。

**禁的是「執行安裝指令」這個動作本身**，不是「我有沒有挑套件」——package.json 不是自己改的也一樣。**例外（不算新增安裝）**：worktree 起手序列第 3 步的初始化指令／不帶參數的 `npm install`，且 lock 檔自上次安裝後**沒有變動**（只裝既有鎖定內容）。**ff／rebase 後必查**：`git diff <舊 HEAD> <新 HEAD> -- package.json package-lock.json` **非空就停**，列出三類給使用者裁定或親自執行：①新套件（含新執行期相依）②跨大版升級（如測試框架 4→5）③鎖法變動（版本範圍符號、`overrides`、lockfile 版本）。❌ 反例：worktree 快轉到最新主線後直接 `npm install`——package.json 是協作者 commit 的、一行沒改，但本機 added 123／removed 123／changed 330，含新執行期相依與測試框架跨大版；使用者要在落地前看到清單並自行決定。

**本機環境工具**（brew／全域 npm／pip／uv tool 等機器層 CLI）＝另一軸：可用白名單、三段式使用規則與安裝禁令的權威＝`rules/LOCAL_TOOLBOX.md`——本節只管專案內套件。

## 7. 對話風格

互動風格（結論先行、條列呈現、不反覆道歉、複雜任務先出大綱、語意模糊先列問題）住個人層 `_global.md` §2 互動偏好；本節只放兩條跨使用者都適用的指稱規則。

**討論圖表（mermaid 等）時禁用節點 ID 指稱**：使用者看的是渲染後的圖，看不到 `A1`／`F3` 這類節點代號——指稱某個區塊一律講「圖上的中文文字敘述」（如「①進站的第三格『GET /api/page/sale…』」），可加子圖名／序數輔助定位。節點 ID 只活在原始碼裡，對話中出現＝使用者必須回頭翻 source 才能對上，等於沒溝通。〔二犯：使用者先前已提醒過一次但未被留存〕

**指稱改動寫「檔案＋識別字＋動作」，不用會撞名的抽象詞**：提議或比較方案時，選項表的「做法」欄一律寫成「`<路徑>` 的 `<識別字>` 加／改／刪」（例：「`scripts/diff-report/categories.ts` 的 `SCREEN_KINDS` 加 `login`」），不寫「新增 login 頁型」這類抽象概念。同一個抽象詞在一個專案裡常有多個意思（「頁型」可同時指框架的 layout 外殼、路由主表的頁型分類、差異清單的分類常數）；**非用抽象詞不可時，第一次出現就標明是哪一種**（「差異清單分類 `SCREEN_KINDS`」），並**明說「不動 X」**排除最容易誤會的那個（「不新增 layout」）。與上一條同類失敗：使用者看到的是你的字、不是你腦中的指涉物。❌ 反例：寫「新增 `login` 頁型」，使用者讀成要新增框架 layout，來回三輪才發現雞同鴨講——第一句就寫檔案＋識別字，一輪就過。

## 8. 記憶友善文件格式

**緣起與目的**：寫給使用者的文件與說明，一律以「讀者可能不記得先前脈絡」為前提撰寫——文件是使用者的外部記憶，格式的目標是把記憶負載降到最低。

**適用範圍**：制度檔、專案 docs、外部筆記、對話中的說明與回報——所有寫給使用者讀的產出。本節是 §7 對話風格與各專案個人層排版偏好的強化版；條文衝突時以本節為準。

| 規則 | 做法 | 反例（禁止） |
| --- | --- | --- |
| 條列與表格優先 | 複雜資訊一律用條列式或表格呈現；連續敘事段落不超過三至四行 | 整段長敘事，關鍵資訊埋在段落中間 |
| 操作步驟明確化 | 需要動手執行的內容，寫成有序步驟（第 1 步、第 2 步……），每一步附指令或具體動作，不省略「理所當然」的步驟 | 「照往常方式部署即可」 |
| 名詞解釋區塊 | 文件內出現專業名詞或專案自創詞時，於該文件（長文件則該節）底部加「名詞解釋」區塊集中說明；正文第一次出現處仍依 §4 給完整中英文 | 只在正文夾帶解釋一次，之後全用簡稱 |
| 禁自創縮寫與口語化 | 寫完整句子與完整詞彙；不用自創縮寫、不用口語省略句。已登記的指定簡稱（§4）與多次出現的標準技術縮寫（SSR、TTL）除外 | 「這個 fn 跑完把 rtn 值丟給前面那個」 |
| 不依賴讀者記憶 | 引用其他檔案時給完整路徑與節號；同檔引用給節號；不寫「如前述」「上面提到的那個」 | 「用之前討論過的做法處理」 |
| 團隊可見文件禁個人工作流語彙 | 讀者是協作者或其他對外對象的文件（repo `docs/` 全域——含自家前端夾、給協作者的同步單、入版控的規劃文件）**不寫 milestone／sprint 代號**（示意：A、A-S1、Z2…）、**不寫派工與驗收敘事**（怎麼拆批、派給誰、驗了什麼）；**內部代號改白話**（示意：「Z2」→「首頁公告區塊伺服器端渲染」）；同步單只寫三件事：**改了什麼、請對方做什麼、要對方確認什麼**。內部代號只住外部筆記與 commit message。判準一句話：「協作者讀到這個詞要不要翻我的筆記才懂？」要＝不能寫 | 犯過兩次：一次是給其他角色看的介面文件夾帶了自己的內部語彙；另一次是自己角色資料夾裡的規劃文件寫滿 milestone 代號與分批敘事——即使是自己的資料夾，repo `docs/` 一律是團隊看得到的專案文件 |

名詞解釋：

- **記憶負載（memory load）**：讀者為了理解內容，必須暫存在腦中的背景資訊量。本節所有規則的共同目標＝把它降到最低。

## 變更紀錄

| 日期 | 異動 |
| --- | --- |
| 2026-11-09 | memory 稽核落地：§1 規則 1 加「批次授權可被收回、不延續到下一輪；每輪要當下『review ok』；review 回報列改了哪些檔＋重點寫法；文件類改動併同一輪」；§5 建立補「建完 `git log --oneline -1` 核 tip 屬預期分支史」、起手序列第 3 步與 dev server 啟動句的 node 版本改為「依該專案 project-facts、不寫死數字」、dev server 生命週期加「使用者複查期間不關（派工單寫禁止 pkill；收工＝下班／合併／換窗，複查中不算）」；§6 加「禁的是執行安裝指令本身；`init:worktree`／無參數 `npm install` 且 lock 未變不算新增；ff／rebase 後 `git diff -- package.json` 非空就停、列三類裁定」；§7 加「指稱改動寫檔案＋識別字＋動作」＋反例；§8 表加一列「團隊可見文件禁個人工作流語彙」。 |
| 2026-11-09 | 保鮮第 8 輪：§1 規則 1「合併同理」加作者專案的例外——以專案 `CLAUDE.md` 禁止行為 4 為準，commit 完成即 ff 併回目標分支（使用者定：該專案以專案 CLAUDE.md 為主）；commit 時機、禁 push／PR 不變。 |
| 2026-11-09 | §1「合併同理」的作者專案的例外移到該專案個人層 `PERSONAL.md` §2（專案規則不住通用層）；本條改為「除非專案個人層明文覆寫」。 |
| 2026-11-11 | §5 新增 §5-2「使用者與 AI 在同一個 worktree 並行改檔」：檔案分區、改完才審、歸因靠 git（同檔兩邊改無法逐行歸屬）、review 使用者改動後才 commit、commit 分開、測試歸因、dev server 複查期間不關（緣起：作者專案的某次 UI 工項之後，使用者提議手動調 UI 與派工並行，規則寫入免每輪重講）。 |
| 2026-11-12 | 筆記 profile 化那一批：§3 戳記 `mode=<lite\|full>` 改 `profile=<notes-名>`；「待辦」段、≥ 20 條訊號、被擠出內容去向、警語長期慣例去向改依 profile 契約欄位；§5-1 第 6 條 sprint 檔括號改依 profile。 |
| 2026-11-20 | §1 規則 1 改為「commit 時機預設不主動（個人層可覆寫）」：寫明本條管時機、不管指令權限；補覆寫方式（指向 MAINTENANCE §一-2-2）與「為什麼預設不主動」；「合併同理」的團隊措辭改依授權類判準；作者專案的專屬事件（兩次自動 commit 的 SHA、分支誤併、協作者職稱措辭、批次授權收回）移到該專案個人層。連動 `SESSION_LOOP.md` 收尾清單第 5 步、`LOCAL_TOOLBOX.md` git 列。緣起：使用者指出規則 1 源自作者的專案。 |
| 2026-11-20 | §3「讀取必須是可核銷的動作」條的事件註記去掉日期與型號（公開化 B 段 prompt-audit M4，同一事件在 `skills/ko/SKILL.md` 一起改）。 |
| 2026-11-24 | 公開化去識別化：作者專案名稱與內部專名（內部代碼、後端函式與檔名、筆記檔名）改成泛稱或刪掉實例子句，事件與規則本體不變；改寫到的句子一併拿掉內文日期。 |
| 2026-11-24 | 內文日期瘦身（CODING_STYLE §6-1）：修改足跡標籤（〔…立／增訂／定〕）刪除；正反例與實證留事件、刪日期；查證錨點留出處與版本號、刪日期；只剩歷史的子句刪除。 |
| 2026-11-24 | §5 起手序列：第 3 步改為「跑專案 `CLAUDE.md` 寫的 worktree 初始化指令」（以 `init:worktree` 這類指令為示意）；刪除原第 4 步（`nuxt prepare` ENOENT 繞法，作者專案查證後屬舊史、前提已失效）；dev server 段的固定 port 3000 改為「專案的預設 port」；安裝禁令例外改指第 3 步；專案權威檔路徑不再寫死。 |
| 2026-11-24 | 公開化精簡（本文 245 → 161 行）：§3 HANDOFF 骨架搬到 `templates/HANDOFF.template.md`、刪開頭歷史說明；§2 壓縮儀式只留原則，做法交給 profile 契約第 6 欄（刪舊 full 結構的 `archive/sessions-*` 動作與已移出的筆記壓縮 hook）；§1 狀態單源改指 profile 第 2 欄、通知縮成指標；§7 互動風格改指個人層 §2；§8 緣起改中性說法，病況移到使用者全域個人層；其餘併掉換行、修 §5 單例條漏改的 port 3000。規則本體不變。 |
| 2026-11-30 | 保鮮掃描修正：§5 新 worktree 起手序列第 2 步改寫成實際指令（在 claude-workflow 根目錄跑 `./bootstrap.sh <專案名> <主 repo 路徑>`），原文「主 repo root 跑」字面會誤導。 |
| 2026-12-03 | 改名：repo 名 `claude-workflow` → `agent-relay-kit`（內文全改；變更紀錄表保留舊名，那是歷史）。 |
| 2026-12-04 | §5「worktree」條的個人層 symlink 例外拿掉 `.claude/rules/`：通用制度檔改佈署到使用者層 `~/.claude/agent-relay-rules/`，不再放進專案。 |
| 2026-12-07 | 公開化去識別：作者專案的真實代號、檔名、路徑換成虛構或泛稱，外部 commit 編號改佔位，職場稱謂改中性說法（原則與正反例不變）。 |
| 2026-12-07 | 公開化去識別（第 3 批）：正文殘留的作者專案事件、內部名稱與重構用語改成通用說法或標示意（事件教訓不變）；公開前一次性例外：變更紀錄舊列裡的專案名稱與重構用語一併改泛稱（上線後恢復「歷史不回寫」）。 |
| 2026-12-09 | 變更紀錄舊列措辭改中性：11-24 那列括號裡的專名類別改為「內部代碼」（公開前一次性例外）。 |
| 2026-12-09 | 變更紀錄 2026-12-04 那列的節號更正為 §5（worktree 紀律在 §5）；筆記 profile 批的內部批次代號改泛稱（公開前一次性例外）。 |
| 2026-12-10 | §1 輔助網條：舊說法「複合指令攔不到」實測已不成立（複合指令攔得到、換寫法才漏），改寫並指向 `KNOWN_ISSUES.md` §1 全文。 |
| 2026-12-15 | 累積差異複查修正：§5 新 worktree 起手序列第 2 步補「副本分開時一律在生效副本跑 bootstrap」，指向 `docs/SETUP.md`「維護者：生效副本與開發副本分開」。 |
| 2026-12-22 | 補丁審計第二批：§1 規則 2 觸發點補「未定案的事不寫進筆記」（自 `SESSION_LOOP.md` 原判準節併入）。 |
| 2026-12-22 | §3 `/ko` 的回報改為固定三欄的開工摘要，拿掉「寫不出要點＝沒讀」的證明要求。 |
| 2026-12-30 | §1 規則 2「筆記放哪」、§3「存放」的筆記路徑出處改成本機設定檔（權威指 `NOTES_ARCHITECTURE.md` §2-1）。 |
