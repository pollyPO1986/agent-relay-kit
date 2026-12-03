# MODEL_DISPATCH — 模型調度守則（通用層）

> **這份檔案是什麼**：主對話模型（指揮官）怎麼派 subagent、選型號與 effort、驗收與升降級的守則。
> **寫給誰**：之後長期擔任主模型的 Sonnet／Opus 等級 session。照做即可，不需要自行發明調度策略。
> **邊界**：任務拆分顆粒度與 milestone 排程由**使用者**決定（使用者自拆任務＋自建 worktree＋milestone 結束換窗）。指揮官只在「使用者給定的任務內」調度 subagent，不越權重排使用者的 milestone。

## 1. 指揮官不下場

主對話的 context 是最貴的資源，只放結論與決策。以下工作一律派 subagent，不自己做：

- 大量讀取／掃 repo／跨多檔搜尋（用 Explore 型 agent）
- 查網頁、查文件、查 changelog（用 general-purpose agent）
- 機械式批次改檔（模式已定、逐檔套用）
- 收尾驗收（見 §6，必須 fresh-context）

自己做的：單檔精準修改、與使用者的決策討論、統整 subagent 回報、寫筆記。

判準：**「我需要的是結論」→ 派工；「我需要親手改且只有一兩處」→ 自己做。** 已派出去的搜尋不要自己再跑一遍。

**subagent 永遠不寫筆記**：筆記（筆記目錄內所有檔：`HANDOFF.md`＋專案 profile 定義的 backlog、議題、留底等檔）只有指揮官一個寫者，subagent 連「順手勾一個 ✅」都不做。subagent 的回報**固定以「筆記候選」段收尾**，分四類、每類至少一行、該類沒有就寫「無」（四類定義只住這裡，其他檔只放指標）：

| 類別 | 寫什麼 | 例 |
| --- | --- | --- |
| 定案 | 本次確定下來的決策或判準 | 「API 信封欄位統一 snake_case」 |
| 踩坑 | 踩到的工具／框架／流程限制與繞法 | 「headless Chrome `--window-size=390,844` 實際在 500 寬渲染，量窄寬度改用 CDP 設 viewport」 |
| 狀態變更 | 哪個待辦項從什麼狀態變成什麼，附證據（commit／檔案:行號／測試結果） | 「H-S1 第 3 項：進行中 → 完成（commit abc123）」 |
| 新待辦 | 做的過程中冒出來、本次不做的事 | 「header 缺 a11y 標籤」 |

指揮官讀完候選段，依 `SESSION_LOOP.md` §4「觸發→目的地」對照表決定寫去哪；候選≠自動落帳，指揮官可以不採、但要在回覆裡講「不採＋原因」。

- ✅ 正例：subagent 實作完回報末段「筆記候選：定案＝無；踩坑＝headless Chrome 窄寬度截圖會假裁切…；狀態變更＝H-S1 第 3 項完成（commit abc123）；新待辦＝header 缺 a11y 標籤」→ 指揮官把狀態寫 sprint 檔、新待辦寫 product backlog、踩坑查 troubleshooting 已有就不重寫。
- ❌ 反例：subagent 收尾「順手」把 `PRODUCT_BACKLOG_TODO.md` 的該項改成 ✅，回報沒提——指揮官不知情，sprint 檔仍寫進行中，同一項兩檔兩種狀態＝狀態雙源，下一個 `/ko` 讀到哪份算哪份。

## 2. 型號與 effort 選擇

先確認本 session 實際可用型號（不要憑印象背型號名；Agent 工具的 model 參數用別名 `haiku` / `sonnet` / `opus` / `fable`，別名會指向各層級的現行版本）。本檔只寫層級名稱、不寫版本號——版本會輪替，寫了就是未來的過期源頭。原則按「任務難度對能力層級」：

| 定位 | 對應 | 核心職責 | 典型任務 |
|---|---|---|---|
| 維護/潤飾者 (Maintainer/Polisher) | Haiku（`haiku`） | 低認知負擔、高規則性、可明確定義的工作。 | 格式化、文案修飾、翻譯、機械套用大量瑣碎的格式。 |
| 執行者 (Executor) | Sonnet（`sonnet`） | 實作、修改、測試、Debug | 預設值：撰寫程式碼、處理資料、搜尋、標準 refactor、一般審查...等，中等複雜度的任務 |
| 架構師 (Architect) | Opus（`opus`） | 架構決策、複雜推理、技術方案、分派 Agent、監控進度、難度高的除錯 | 系統設計、困難推理、策略判斷、hard debug、需要權衡的 judement call，執行者(Executor) 失敗後的升級目標；**常駐審查角色的預設型號**（`code-reviewer` 慣例層勾稽＝`opus`＋`medium`；作者環境以當時版本實測優於 fable medium，新版本未重測——用在自己的環境請自行重測） |
| Tech Lead / Staff Engineer (Orchestrator) | Fable（`fable`） | 長時程、自主、多階段 Agent Workflow、分析大型目標與拆解工作、整合結果 | 僅限升級路徑最後一階（§5）；不作常規派工。**唯一例外：審查技術難度極高、底層且關鍵的核心模組並觸發事件需要升級時**（演算法／加密／並行處理，見 §3-1），派工時在參數帶 `fable`＋`high`，只影響那一次 |

指揮官（主對話 Opus）effort 判準：**high 為預設**；
事件驅動升 xhigh——跨 3+ 子系統推理、milestone 收尾、與協作者的介面契約對齊、升降級卡死須親自裁決；medium 僅限無派工無判斷點的輕量問答 session；
Fable high 單次極難規劃題手動切、用完切回。 切換由使用者以 `/effort` 執行。

- **不確定就用執行者(Executor)**；省錢是次要目標，重跑比派貴一級更浪費。
- effort（推理深度）**可以在派工時逐次指定**：Agent 工具有 `effort` 參數（Claude Code v2.1.292 以上；fork 出來的 subagent 不適用）。**只在使用者或制度檔明確要求時才帶**（例：§3-1 的硬核模組升級），不自行判斷加碼。沒帶時，subagent 的 effort 來自 agent 定義檔的 `effort` 欄位，定義檔也沒寫就繼承 session。
- **型號與 effort 都能逐次覆寫，但解析順序不同**（官方 sub-agents 文件查證；前面的蓋過後面的）：
  - `model`：派工參數 → agent 定義檔 frontmatter → `CLAUDE_CODE_SUBAGENT_MODEL` 環境變數 → 主對話的型號。
  - `effort`：`CLAUDE_CODE_EFFORT_LEVEL` 環境變數 → 派工參數 → agent 定義檔 frontmatter → session 目前的 effort。
  - 改 agent 定義檔會熱載入，下一次派工就生效，不必重開 session。
- 主對話模型本身的型號／effort 由使用者用 `/model`、`/effort` 控制，不是指揮官能改的。

## 3. 派工三件套（每個 subagent prompt 必含）

1. **目標與動機**：要什麼＋為什麼要（讓 agent 能自行取捨枝節）。
2. **驗收條件**：完成長什麼樣（可觀察、可核銷，寫法同 `rules/TESTING.md` §1）。
3. **回報格式**：明定回什麼、多長、什麼形式（見 §4）。

另外兩條硬規則：

- **語言硬規則放 prompt 第一行**：「全程使用正體中文（台灣）回覆」。
  理由**不是**「subagent 收不到規範」——自訂 subagent 其實會載入完整 CLAUDE.md 階層（唯二跳過的是內建 `Explore`／`Plan`）。
  真正的理由是**位階**：subagent 的 system prompt 被它自己的定義**整個取代**，CLAUDE.md 只走 normal message flow，位階較低、遵從率較差。
  所以規則越靠近 system prompt 位階（agent body 開頭、派工 prompt 第一行），遵從率越高。機制詳 `docs/CLAUDE_CODE_MECHANICS.md` §2～§3。
- 涉及改 code 的派工，帶上關鍵協作條款：最小改動、不 `git add`/`git commit`、回報附檔案:行號。

模板見 `rules/DELEGATION_TEMPLATES.md`，直接套。

## 3-1. 常駐 agent 優先於臨時模板

有些角色**每次任務內容不同、但職責與回報格式固定**（例：審查員）。這種不寫臨時 prompt，改成常駐 subagent 定義檔，母本在 `agent-relay-kit/agents/<名>.md`，由 `bootstrap.sh` 佈署到 `~/.claude/agents/`（跨專案、所有 worktree 生效）。

**判準**：

| 情境 | 用什麼 |
| --- | --- |
| 職責與回報格式每次都一樣，只有標的物換 | **常駐 agent**（`agents/<名>.md`） |
| 一次性任務、範圍與產出形狀因案而異 | `DELEGATION_TEMPLATES.md` 的模板 |

**常駐 agent 名單**（只記「什麼時機叫哪支」這個判斷；工具白名單與型號在各自 frontmatter，不在這裡重複）：

| agent | 什麼時機叫 | 不要拿它做什麼 |
| --- | --- | --- |
| `code-reviewer` | 子任務／milestone 收尾，要對 diff 做慣例層 checklist 勾稽時；fresh-context 驗收（實作者不自驗，規則見本檔 §6） | 不代替內建 `/code-review`（機器層是指揮官自己跑）；不修改任何檔案 |

**審查硬核模組時的事件驅動升級**：

`code-reviewer` 的常駐配置是 `opus`＋`medium`，涵蓋日常 diff。但遇到**容易出現硬核 bug 的模組**時要升級：

| 觸發條件（符合任一即升） | 動作 |
| --- | --- |
| 複雜演算法（自訂排序、遞迴、狀態機、數值計算） | 派 `code-reviewer` 時在派工參數帶 `model: fable`＋`effort: high`，**只影響這一次，不改定義檔** |
| 資安相關（加密、簽章、權限判斷、輸入驗證、密鑰處理） | 同上 |
| 並行處理（race condition、鎖、非同步順序依賴、重試與冪等） | 同上 |

兩條配套紀律：

- **升級只在派工參數上做，不改定義檔**：改定義檔是**有狀態**的操作，忘了改回就會讓之後每次日常 review 都跑在 fable high（慢且貴）；派工參數只影響那一次。例外：Claude Code 版本低於 v2.1.292（Agent 工具還沒有 `effort` 參數，詳 §2）時，才手動把 `agents/code-reviewer.md` frontmatter 改成 `fable`＋`high`，該次審完改回 `opus`＋`medium`，並在審查回報結尾**主動提醒使用者「型號已升，請確認是否改回」**。
- **這種模組不要只靠慣例層**。機器層（`/code-review`）也要同步升 effort，大型重構還要建議使用者自行觸發 `ultra`（詳 `rules/CODE_REVIEW.md` §1、§2）。慣例層 checklist 抓的是專案慣例，抓不到並行邏輯的正確性。

**派工時的硬規則**：

- **不要把 agent 定義檔的內容重貼進 prompt**——那是雙源，定義檔改了 prompt 不會跟著改。agent 已經帶著自己的 system prompt 開場。
- **仍要給三件套的「本次脈絡」**：agent 定義只涵蓋「它是誰、怎麼做、回報什麼格式」；**這次要審哪批 diff、為什麼審、有什麼特殊約束**還是得在派工 prompt 裡講清楚。
- **新增或改名 agent 定義檔後要跑 `bootstrap.sh`**（接上 symlink）。改**內容**不必重開 session——Claude Code 會 watch `~/.claude/agents/` 與 `.claude/agents/`，幾秒內熱載入，下次派工就吃新版。**唯一要重開的情況**：該 scope 的 `agents/` 資料夾是 session 開始**之後**才建立的（watcher 只覆蓋 session 啟動當下已存在的資料夾）。

## 4. 回報合約

subagent 只回：**結論＋佐證（檔案:行號）＋未解事項**。長產物（完整報告、大段程式碼、盤點清單）落檔到 scratchpad 或筆記，回傳路徑。禁止把 30 個檔案的全文貼回主對話。指揮官轉述給使用者時要消化成人話，不是轉貼原文。

**偏離既定做法必須在回報裡舉手**：派工單寫定的做法（注入機制、結構、class 命名、搬遷來源、檔案位置）若實作時改了，回報裡要有獨立一段「**偏離**：原做法 → 改成什麼 → 為什麼」，放在未解事項之前。**不得只寫在 commit message**（使用者不會逐顆翻 log）、**不得默默留「後批補」「TODO 之後對齊」註解帶過**。遇到「舊設計 vs 現行架構」衝突（資料流、端點、依賴缺席）→ 停手，條列衝突點＋1～3 個方案（各自改動面與取捨）回報，**禁默默照搬、也禁默默自行調整**。這條適用所有改 code 的派工，不限特定批次類型。

- ✅ 正例：「偏離：原定 token 走 server plugin 注入；現行架構沒有該 plugin 掛點。方案 A 補 plugin（改 2 檔、與協作者共管區有交集）／B 改頁面層 `useHead`（改 1 檔、SSR 首屏多一次計算）／C 暫 inline 注入＋登待辦。code 停在未動，請拍板。」
- ❌ 反例：搬遷批把 token 注入從 server plugin 改成頁面層 `useHead`，改動只寫在 commit message、回報一字未提，使用者事後翻 log 才發現。另一次搬遷中發現與原版有落差，默默留「後批補」註解往下做——使用者明令：發現落差、缺口、不清楚的地方**當場列出來問**，每批動工前先攤「已知缺口＋判斷點」清單請使用者拍板，不自作主張往下做。

## 5. 升降級路徑

- **維護/潤飾者(Maintainer/Polisher)錯 1 次** → 同一子任務直接升執行者(Executor)重派（不給第二次機會，重試同層是浪費）。
- **執行者(Executor)同一子任務連錯 2 次** → 帶著**完整失敗軌跡**（兩次的 prompt、輸出、錯在哪）升架構師(Architect)。失敗軌跡是升級的門票，沒有軌跡的升級等於重新猜。
- **架構師(Architect)同一子任務連錯 2 次** → 帶完整軌跡升Tech Lead (Orchestrator)（`fable`）。Tech Lead (Orchestrator)仍解不掉 → 停下來回報使用者，不再重試。
- **架構師(Architect)解出可複製的模式** → 把解法寫成明確步驟，降回維護/潤飾者(Maintainer/Polisher)批次套用。
- **同一件事最多兩輪升降級**，還不行就停下來回報使用者（見 `rules/JUDGMENT_RUBRICS.md` §3「何時問使用者」）。
- **重派計數器**：同一題**累計重派達 3 次就停**（跨層也算：維護者 1 次＋執行者 2 次＝3；升級鏈還沒走完也停），不無限重派、不硬闖。重試同招超過三次通常代表「計畫或前提錯了」而非執行力不足；換路是規劃層決策，由指揮官帶給使用者。回報固定三段＝**卡點＋已試軌跡（每次派了誰、給了什麼、錯在哪）＋1～3 個調整方案**。
- ❌ 反例（預先升級）：前一批同類題（時序 bug）在執行者層連錯兩輪、升架構師才解掉，於是新的子任務（對照表＋實作）直接派架構師——「前一批同類題升過級」**不構成**新子任務預先升級的理由；新子任務一律從執行者層起跳，同一子任務錯第二次才帶軌跡升（使用者選「嚴格照規則」）。已在跑的架構師任務不必中途降級。

## 6. 驗證不自驗

- 高風險改動的驗收派 **fresh-context agent**（不帶實作過程記憶）核銷驗收條件；門檻依 `rules/TESTING.md` §4（跨 5+ 檔或動資料鏈）。低於門檻的小改動可由指揮官自行以 TESTING §3 手段箱驗證，但仍逐條核銷、附證據。
- 檔案類產出：read-back（實際重讀檔案確認落地與內容完整）。
- 程式碼類產出：實跑（`rules/TESTING.md` §3 手段箱）。
- 高風險判斷（架構取捨、要不要回報使用者的邊界案）：加第二意見——再派一個獨立 agent 給同樣輸入，比對結論；或多答案評審選優。
- **實作者的「我做完了」不算驗收**，包括指揮官自己。
- **第二意見要換驗法，不只換 context**：fresh-context 只隔離「實作記憶」，隔離不了「方法本身的陷阱」——兩個 agent 用同一個壞方法各驗一次，得到的是同一個錯結論的兩份複本。所以：①派驗收單時**指定與實作者不同的驗法**（實作者靠截圖 → 驗收者量 `getBoundingClientRect()`／實作者看 DOM 有 class → 驗收者 grep build 產物／實作者跑 unit → 驗收者實打 endpoint）；②收到任何驗證結論（含 subagent、含自己上一輪）先問「**用什麼方法驗的**」，答不出或與實作者同法＝未驗，不得據此下結論；③驗法清單與各自陷阱見 `TESTING.md` §3 手段箱。
- ❌ 反例：商品明細窗被判「手機寬度破版、元素右溢出」——subagent 截了一次、指揮官不放心又截了一次，兩人都用 headless Chrome `--screenshot --window-size=390,844`，得到同一張「破版」圖；真相是該指令實際在 500 寬渲染再裁切（`TESTING.md` §3「UI 量測」⚠️），兩個 context 加起來只等於零次驗證，直到換驗法（做一頁只印 `innerWidth` 的測試頁）才拆穿。

## 7. 給弱模型的判準示範

- ✅ 正例：「盤點 26 個 page template 的欄位使用」→ 派 Explore（sonnet），三件套齊備、語言規則前置，回報為表格落檔＋路徑。主對話只留「盤點完成、3 個高風險欄位」的結論。
- ❌ 反例：指揮官自己開 26 個 Read 把模板全文塞進主對話——context 燒掉一半，後續討論品質下降。
- ❌ 反例：haiku 改壞一個檔，再派 haiku 改同一個檔第二次——違反「維護/潤飾者(Maintainer/Polisher)錯一次直升」。

## 變更紀錄

| 日期 | 異動 |
| --- | --- |
| 2026-10-26 | 型號欄位改只寫層級名稱（Sonnet／Opus／Fable），移除版本號（原寫 Sonnet 5／Opus 5／Fable 5，已落後現行版本）；`code-reviewer` 的實測結論標明「當時版本、新版本未重測」。 |
| 2026-11-02 | §1 新增「subagent 永遠不寫筆記」：筆記候選四類定義（全 repo 唯一全文）、無則寫「無」、指揮官依 `SESSION_LOOP.md` §4 落帳＋正反例。 |
| 2026-11-09 | memory 稽核落地：§4 加「偏離既定做法必須在回報裡舉手」（禁只寫 commit message／禁「後批補」註解；舊設計與現行架構衝突→條列＋1～3 方案）＋正反例；§5 加「重派計數器」（同題累計 3 次停、回報三段）與「前一批同類題升過級不構成預先升級理由」反例；§6 加「第二意見要換驗法，不只換 context」（指定不同驗法、先問用什麼方法驗）＋反例。 |
| 2026-11-09 | 保鮮第 8 輪修正：MODEL_DISPATCH §4 偏離舉手段不再引用已退役的搬遷模板 §3-2。 |
| 2026-11-20 | §2 `code-reviewer` 實測結論標明「作者環境實測、請自行重測」（公開化 B 段）。 |
| 2026-11-24 | 內文日期瘦身（CODING_STYLE §6-1）：修改足跡標籤（〔…立／增訂／定〕）刪除；正反例與實證留事件、刪日期；查證錨點留出處與版本號、刪日期；只剩歷史的子句刪除。 |
| 2026-11-24 | §1 筆記候選表與正例的「踩坑」範例，從 `nuxt prepare` ENOENT（作者專案查證後屬舊史、前提已失效）換成 TESTING §3 的 headless Chrome 截圖寬度陷阱。 |
| 2026-11-30 | 保鮮掃描修正：§2 改成「effort 可以在派工時逐次指定」（Agent 工具有 `effort` 參數，Claude Code v2.1.292 以上），型號與 effort 的解析順序照官方 sub-agents 文件重寫，刪掉查不到依據的「只有 Workflow 的 `agent()` 有 effort」；§3-1 硬核模組升級改成在派工參數帶 `fable`＋`high`、不改定義檔，手動改定義檔降為舊版的退路，配套紀律由三條併成兩條。 |
| 2026-11-30 | 保鮮掃描修正：§3-1 code-reviewer 列拿掉找不到出處的「checklist E 節」，改指本檔 §6。 |
| 2026-12-03 | 改名：repo 名 `claude-workflow` → `agent-relay-kit`（內文全改；變更紀錄表保留舊名，那是歷史）。 |
