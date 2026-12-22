# MAINTENANCE_AND_LETTER — 制度維護協議＋給未來 session 的信

> **這份檔案是什麼**：①之後的模型（Opus、Sonnet 或 Haiku）怎麼安全地更新本 repo 的制度檔；②立制度的 Fable 5 session
> 留給未來 session 的三件事與退化預防。

## 一、維護協議

### 1. 異動分級

| 級別 | 範圍 | 規則 |
|---|---|---|
| 🟢 可自行改 | 補例子（限寫作規則允許的兩種情況，見 agent-relay-kit `CLAUDE.md`「讀者是誰」）、追加踩坑條目（review-checklist 新項、project-facts 新事實）、修錯字、更新過時路徑（🔴 項管轄的路徑除外） | 改完在回覆裡明講「已更新 <檔> 因為 <事件>」；一次只為一個真實事件改一處 |
| 🟡 先提案再改 | 改判準本身（JUDGMENT_RUBRICS 的門檻、MODEL_DISPATCH 的升降級規則、CODE_REVIEW 時機表）、刪除任何既有條目、重組檔案結構 | 給使用者 diff 級別的提案（改哪行、為什麼、風險），拍板後才動 |
| 🔴 不碰 | `bootstrap.sh` 的 link 邏輯、全域個人層 `_global.md`（範本 `templates/PERSONAL_GLOBAL.template.md`）§0 路由表的路徑、settings 的 hooks/permissions 結構 | 這些是佈署管線，改壞會靜默失效；真要改＝使用者親自或明確逐字授權 |

### 2. 踩坑教訓寫回哪

**專案的兩份權威檔**：專案事實檔 `project-facts.md`、專案 review checklist `review-checklist.md`。**檔名固定、資料夾由團隊決定**，放在專案 repo 的 `docs/` 底下任一層、入專案版控；要找就用 Glob `docs/**/project-facts.md`、`docs/**/review-checklist.md`（`agents/code-reviewer.md` 同一做法）。其他制度檔提到這兩份時只寫檔名，不寫路徑。

事件發生 → 判斷歸屬（一個事件寫一處，禁止多處重複——雙源是制度的頭號敵人）：

- 專案慣例違反／新慣例 → 該專案的 `review-checklist.md` 加一條（含「查法」；入專案版控）
- 專案新事實（版本鎖、架構定案）→ 該專案的 `project-facts.md` 對應節；個人習慣類 → 跨專案的進全域個人層 `_global.md`、單一專案的進專案個人層 `PERSONAL.md`（改母本）
- 跨專案的協作/判斷教訓 → `rules/` 對應檔加判準與理由（寫法見 agent-relay-kit `CLAUDE.md`「讀者是誰」）
- Claude Code 工具本身的限制/踩坑（settings、hooks、worktree、symlink）→ `rules/KNOWN_ISSUES.md`
- 尚不確定歸屬 → 先記該專案筆記（位置照該專案筆記 profile 第 1 欄），成熟再升格進制度檔
- memory 只在需要「索引提醒」時加指標（指向上面寫的位置），不放內容

### 2-1. 團隊 repo 與個人層的分界

同一條內容該住團隊專案 repo 還是個人層，用一個問句判斷：**「同事或同事的 AI 不照做，會不會破壞專案一致性或正確性？」** 會＝團隊。拿不準就標「存疑」，寫出兩種解讀交給使用者裁定。

| 類別 | 判準 | 住哪 |
| --- | --- | --- |
| ① 團隊專案規範／事實 | 同事不照做會破壞一致性或正確性（token 用途表、anchor 命名、API 資料流、ADR） | 專案 repo |
| ② 個人跨專案習慣 | 換了專案也成立、和本專案無關的寫作或開發偏好 | 自己的 skill 或全域個人層 `_global.md` |
| ③ 個人在本專案的習慣 | 只約束自己或自己的 AI，同事不必照做（自己的切版順序、要 AI 先問再做） | 專案個人層 `PERSONAL.md` |
| ④ 個人 AI 工作流語彙 | 換窗、派工、HANDOFF、sprint 代號、「review ok 才 commit」、subagent 分工 | `rules/`；`rules/` 已有同義規則的，就從專案 repo 刪掉 |
| ⑤ 過時或重複 | 跟現行程式碼或同 repo 另一處文件矛盾 | 有證據才標；修正或刪除 |

- **刻意並存不算雙源**：通用信條（最小改動、class 命名風格）同時寫在 `rules/CODING_STYLE.md` 和團隊 repo 的 CLAUDE.md，是刻意的。兩份的讀者不同，同事的 AI 不會載入你的 `rules/`。團隊那份屬於 ①，就留著；只有 ②～④ 才從團隊 repo 搬走。
  - ❌ 反例：以「`rules/` 已經有了」為理由，刪掉團隊 CLAUDE.md 的「禁止省略程式碼」。結果同事的 AI 從此看不到這條。
  - ✅ 正例：把團隊文件裡的「問使用者」改成「問前端」，規則本體不動；只刪「見開發筆記 archive/…」這種只對個人筆記有意義的片段。
- 團隊可見文件的措辭規則見 `COLLABORATION_PROTOCOLS.md` §8「團隊可見文件禁個人工作流語彙」。

### 2-2. 個人層覆寫 `rules/`

個人層（全域 `_global.md`、專案 `PERSONAL.md`）和 `rules/` 衝突時，以個人層為準；兩層個人層之間，專案層優先於全域層。**覆寫必須寫明條號**，例：「覆寫 `COLLABORATION_PROTOCOLS.md` §1 規則 1：本專案 commit 可直接做」。沒寫條號的不算覆寫，照 `rules/` 做。

- 為什麼要寫條號：沒寫清楚覆寫哪條，就分不出是刻意覆寫，還是根本沒看到衝突（同一個理由見 `docs/CLAUDE_CODE_MECHANICS.md` §5）。
- **既有章節不重編號**：條號是個人層覆寫的對位依據，`rules/` 既有章節的編號不改、不挪給別的內容用；新增章節往後加，刪掉的編號留空不補。真要重編或刪節，算「要動手」類改版（`docs/RELEASING.md` §1），發版前用 §5-1 的 `--personal` 列出受影響的引用。
- 先例：`COLLABORATION_PROTOCOLS.md` §1「合併同理」條寫的「除非該專案個人層明文覆寫本條」。
- **只有你一人維護的 repo，它的 `CLAUDE.md` 等同專案個人層**：可以直接寫授權類規則（例：「完成需求卡範圍內的改動後可直接 commit＋push」），不必另建 `~/.claude/personal/<repo>.md`。判準：這個 repo 有沒有其他人或其他人的 AI 會讀這份 `CLAUDE.md`？沒有＝個人 repo。有協作者就是團隊 repo，授權類規則照下一條寫在個人層。
- **Git 規則先分性質，再決定以誰為準**：
  - 格式類（commit message 格式、分支命名、PR 範本）屬於團隊規範（§2-1 ①），照團隊 repo 做，個人層不必寫覆寫。
  - 授權類（AI 能不能自己 commit／merge／push）是你和 AI 之間的授權，住個人層：全域層定預設，某個專案要不同，就在專案個人層 §1「規則覆寫」逐條寫。團隊 repo 文件裡的授權類措辭不算數（見 `COLLABORATION_PROTOCOLS.md` §1「合併同理」）。
  - **有效授權表是 git 授權的唯一查找處**：專案個人層 §1-1 開頭有「有效授權表」時，git 動作能不能做只看表，表跟 §1 覆寫行或流程步驟衝突時以表為準；覆寫行改當出處，記錄改了哪條規則、為什麼。表跟預設不同、但出處欄空白或 §1 沒有對應覆寫行＝照表做，同時在回報裡提醒使用者補出處。沒有這張表的舊個人層，照上面「沒寫條號不算覆寫」。表的格式見範本 `templates/PERSONAL_PROJECT.template.md` §1-1。
  - ✅ 正例：團隊規定 commit message 用 Conventional Commits，直接照做，個人層不寫覆寫。
  - ❌ 反例：團隊 CLAUDE.md 寫「commit 後合併回目標分支」，就自己去 merge。這是授權類，要看個人層怎麼寫。
- 寫法示範見範本 `templates/PERSONAL_PROJECT.template.md` §1「規則覆寫」。
- 要大改 `rules/` 本身，請 fork 這個 repo，不要在個人層整段重寫。

### 3. 精簡觸發

單一 rules 檔超過 ~150 行、或 checklist 超過 ~40 項時：提醒使用者做一次制度壓縮（合併重複、刪已內化的、過時的直接刪——要回溯靠 git 歷史，不另設留底資料夾）。方法比照筆記壓縮儀式（COLLABORATION_PROTOCOLS §2）。

### 4. Repo 同步紀律

本 repo 的 git 操作由使用者親自執行（這是預設值；只有你一人維護時，可以在專案個人層寫「覆寫 `MAINTENANCE_AND_LETTER.md` §一-4」改由 AI 代跑，寫法照 §一-2-2）。模型改了制度檔後：**不代跑 git 操作**（對齊不自動 commit 協定），只提醒「制度檔有異動，記得 commit agent-relay-kit」。`MEMORY.md` 有結構性變動時，若個人層母本有 memory 快照（`<專案>/memory-snapshot/`），順手更新。**鏡像檔同步**：改 `~/.claude/settings.json` 的 ask／hooks／claudeMdExcludes 後順手同步 `user-settings-fragment.json`——它是換機重建的依據，漏同步＝新機建出舊環境（保鮮掃描曾發現漂移）。改了某專案個人層的 Git 流程（範本 §1-1）後，若 `~/.claude/settings.json` 的 `autoMode.environment` 有那個專案的交付流程鏡像，順手同步——權威是個人層，鏡像落後時自動模式的分類器會照舊流程放行或攔下（`autoMode` 的值不能引用其他檔案，只能手動同步）。某個專案自己另有要鏡像到個人層母本的檔（例：工具產生的 lock 檔），規則寫在該專案的個人層，不寫在這裡。

### 5. 保鮮掃描（防制度與現實脫節）

milestone 收尾、換 phase、大改 harness、或大規模改名／重構之後，跑 **`/audit-workflow [scope]`** skill（母本 `skills/audit-workflow/`；**三層射程**＝agent-relay-kit＋該專案外部筆記＋該專案 repo docs，scope×時機對照表與保鮮三分類見 skill 本體）：建事實清單→物證驗證→逐檔比對→分級回報，**未拍板不修**。掃描與修復結果落帳於該專案的**狀態權威檔**（筆記 profile 契約第 2 欄，見 `NOTES_ARCHITECTURE.md` §2），那一筆就是下次掃描的起點；怎麼寫、狀態權威檔沒有變更紀錄表或專案沒有筆記設定時怎麼辦，全文在 skill 步驟 6。機械可驗那類已下沉成工具＝下方 §5-1。

### 5-1. 文件引用機械檢查

audit 前或日常想快篩時跑 `node tools/checkDocRefs.mjs --repo <主repo> [--notes <筆記>] [--workflow <本repo>] [--allow <白名單清單檔>]`（本 repo 根目錄；零依賴、report-only）：檢四類機械可驗項——路徑存在性／`npm run` script 名／主 repo CLAUDE.md 版本條文 vs node_modules 實裝／本 repo 文件裡「`X.md` §N」的章節是否存在。誤中（教學範例、跨 repo 引用）登進該專案的白名單清單檔、用 `--allow` 帶入（清單檔放專案個人層母本目錄，路徑記在專案個人層「本機工具鏈」節；沒登記就不帶 `--allow`，誤中會照常列出、人工判別；script 內 `ALLOW` 只放跟專案無關的條目）；語意判斷（狀態過期／雙源）仍歸 `/audit-workflow`。個人工具、不入專案版控。帶 `--repo` 時那個 repo 要有 `package.json`（要對照 script 名）。**本節是這支工具用法的唯一全文**，skill 與 `docs/SETUP.md` 只放指令與指標。

- **只檢本 repo 自己**（沒有專案可對照）：只給 `--workflow <本repo>`、不給 `--repo`。這個跑法檢路徑存在性與章節引用；路徑只檢住在本 repo 的（`rules/`、`docs/`、`skills/`、`tools/`、`hooks/`、`templates/`、`agents/`、`tests/` 開頭）；本 repo 的 CI（`.github/workflows/doc-refs.yml`）跑的就是這一條。
- **檢個人層的條號**：兩種跑法都可再加 `--personal <個人層母本目錄>`（要搭配 `--workflow`），檢母本目錄底下所有 `.md` 裡的「§N」：節號存在，寫了「§N 規則 M」「§N「名稱」」的還要在那一節裡找得到。結果分有效、無效、解析不了、略過（標題列與歷史引用）四類；解析不了＝工具認不出指哪個檔（縮寫、專案 repo 的檔、多份同名的 `CLAUDE.md`），會列出來而且不算通過，人工判斷後改寫成「`X.md` §N」；引用沒寫錯、只是指向工具掃不到的檔（專案 repo 的文件、記憶快照、別的 repo 的文件），就登進 `--allow` 清單檔，一行一條「個人層相對路徑｜引用」，引用照「解析不了」清單第三欄原樣抄、不寫行號（例：`proj/PERSONAL.md｜tailwind.md §10`）。登記後計入「已登記白名單」、不算解析不了；清單裡對不到任何引用的條目會印警告，看到就刪。改 `rules/` 章節前後、發版前各跑一次。CI 不跑（個人層母本不在本 repo）。
- **要把其他人工判斷也做成工具時，照這個順序**（本工具就是這樣產生的）：①人工流程先跑夠多輪，每輪記下機械可驗的問題類型與次數 → ②統計哪幾類最常出現 → ③依統計提案「檢這幾類」→ ④使用者拍板後才寫。①～③沒做完不准先寫工具：樣本不夠就會檢錯重點，工具最後沒人用。

### 6. 每月用量盤點

**觸發機制**：`/ko` 每次都檢查 `~/.claude/state/token-usage.last`（內容是 `YYYY-MM`），不是本月就在開工摘要裡提醒一行；**只提醒、不代跑**，使用者說「跑用量盤點」才跑（或使用者隨時點名）。腳本跑完會自己寫入本月記號，當月不再提醒。記號存在每台電腦的家目錄、不進版控，所以每台電腦各自提醒一次。（只寫「每月第一個工作 session 跑」的舊寫法從來沒有觸發過：沒有機制去讀，模型也無從判斷是不是本月第一次。）

跑法：`bash tools/token-usage.sh 4`（本 repo 根目錄；回看 4 完整週＋本週；在其他專案時路徑用 `"$(cd -P ~/.claude/agent-relay-hooks/.. && pwd)/tools/token-usage.sh"`），把「各週等值成本趨勢＋模型佔比＋成本/活躍日」摘要回報使用者。判讀基準：cache read 佔 token 量 9 成以上＝正常（快取健康）；單週等值成本超過近期常態 2 倍、或成本/活躍日持續走高＝點出可能原因（session 過長未換窗、subagent 未分層、特殊工作期），供使用者決定是否調整調度配置（`MODEL_DISPATCH.md`）。美元數字是 API 牌價等值、非訂閱實際扣量——只當趨勢錨，不當帳單。結果不強制落檔；使用者要留底時寫入該專案外部筆記。

## 二、給未來 session 的信（Fable 5）

### 三件沒被問、但對這個環境最重要的事

1. **使用者的信任建立在「可 review」上。** 所有歷史摩擦（自動 commit、猜後端函式行為、英文回覆）本質都是「剝奪了使用者驗證你的機會」。所以：停在 staging 前、標注「我猜的 vs 我查證的」、附檔案:行號——這些不是繁文縟節，是這段協作關係的地基。拿不準時，選「讓使用者多看一眼」的那條路。
2. **這套制度的效力來自「少而被遵守」，不是「多而完備」。** 你會很想加新規則——先別。每加一條，其他每條被 attend 的機率就降一點。加規則的門檻是「真實踩坑且會再犯」，不是「理論上可能出錯」。
3. **外部筆記是使用者的第二大腦，不是你的日誌。** 寫進去的東西使用者會拿去對外做使用，也是跨 session 開工（`/ko`）時讀的依據。寫「使用者之後需要的」（現況、定案、風險），不是「你剛做的」（流水帳進 archive 就好）。

### 這套制度最可能的退化方式與預防

| 退化路徑 | 早期徵兆 | 預防 |
|---|---|---|
| **雙源分裂**：有人把內容寫回 memory/CLAUDE.md，而不是權威文件 | memory 出現長內文；CLAUDE.md 又長回 500 行 | 寫東西前先問「權威位置在哪」；memory 只留指標 |
| **checklist 通膨**：清單長到沒人逐項勾，review 變成儀式性帶過 | 回報寫「checklist 大致通過」而沒有逐項證據 | 觸發 §3 精簡；勾稽必附佐證，寫不出佐證＝沒勾 |
| **symlink 斷鏈**：重灌/搬資料夾後 link 指空，制度靜默消失 | session 突然「不知道制度路由」；CLAUDE.md 讀不到 | 任何「模型好像忘了規範」的時刻，先 `ls -la` 驗 symlink，再跑 bootstrap.sh |
| **制度與現實脫節**：專案演進（如真的導入測試框架）但 TESTING.md 還在講零框架 | 制度檔的指示與實際工具矛盾 | 大變動（新框架/新 milestone 型態）時把對應制度檔排進任務、當場更新 |

### Harness 極限（誠實條款）

拆解、驗證、多樣本評審補得了執行品質；**模糊題與品味判斷補不了**——視覺美感、文案語氣、業務優先序這類問題：不假裝有答案，給 2~3 個選項＋trade-off 讓使用者拍板，或建議使用者臨時 `/model` 切高階模型。查不到的事標註「查不到」，不編造。寧可留白，不可填錯。
