# CLAUDE_CODE_MECHANICS — Claude Code 可組裝零件原理指南

> **這份檔案是什麼**：Claude Code 有哪些「可組裝零件」（CLAUDE.md／Skill／Subagent／Hook／Settings）、各自何時載入、進誰的 context、成本多少。
> **為什麼需要它**：本 repo 的分層設計（通用層 vs 個人層 vs 專案層）不是美學選擇，是在管理「context 成本」與「規則遵從率」。不懂這層機制就會把規則放錯位置，得到「規範明明寫了但模型不遵守」的靜默失效。
> **寫給誰**：要在本 repo 新增／搬動制度檔的任何 session（含較弱模型）。動手前先確認你要放的東西該用哪種零件。
> **邊界**：這份講**機制**（Claude Code 怎麼運作）。講**架構決策**（我們決定怎麼用）在 `rules/` 各制度檔；講**踩坑實測**在 `rules/KNOWN_ISSUES.md`。
> **佐證來源**：官方 `sub-agents` 文件（v2.1.226 時查證）＋ 本 repo 實測，逐條標注在文內。

## 1. 五種零件對照表

| 零件 | 實體位置 | 何時載入 | 進誰的 context | context 成本 |
| --- | --- | --- | --- | --- |
| **CLAUDE.md 階層** | `~/.claude/CLAUDE.md`、專案 `CLAUDE.md`、`CLAUDE.local.md`、managed policy | session 開場**全量**載入 | 主對話 **＋ 每一隻自訂 subagent** | **高**——永遠佔著，不用也佔 |
| **Skill** | `skills/<名>/SKILL.md`（`name`／`description` frontmatter） | **按需**——模型讀 description 判斷相關才載入全文；或使用者打 `/<名>`；或被 agent frontmatter `skills:` preload | 誰呼叫進誰的 | **低**——不用時只佔一行 description |
| **Subagent** | `agents/<名>.md`（YAML frontmatter ＋ Markdown body） | 被派工時開一個**全新 context window** | 它自己（隔離） | **對主對話近乎零**——只回傳結論 |
| **Hook** | `settings.json` 的 `hooks` 區 | 特定事件觸發，跑外部指令 | 多數事件不進 context（是攔截器）；`SessionStart`、`UserPromptSubmit` 的 stdout 或 `additionalContext` 會注入**主對話**，但**不進 subagent**（見 §3）；要注入 subagent 用 `SubagentStart` 的 `additionalContext` | 多數為零；有注入的事件每次都佔 context |
| **Settings／permissions** | `settings.json` | 啟動時 | 不是 context，是行為約束 | 零 |

**用法判準**：規則要「永遠在場」→ CLAUDE.md（但要極省）；規則「只在做某類事時需要」→ Skill；需要「乾淨眼睛或限制工具」→ Subagent；要「機械式強制」→ Hook／permissions。

## 2. 機制一：Subagent 是「換一顆腦袋」，不是「開一個分身」

官方原話：*The subagent's system prompt **replaces the default Claude Code system prompt entirely**.*

實務意涵有兩個方向，兩個都要記：

- **好處**：你在 `agents/<名>.md` body 寫的字是 **system prompt 位階**——比任何後來丟進來的訊息都硬。要一條規則被確實遵守，寫在這裡最有效。
- **代價**：Claude Code 預設系統提示裡那些理所當然的行為（工具使用紀律、回報紀律、安全紀律）**全部消失**。所以 agent body 必須自帶這些地基。

👉 **給執行模型的具體規定**：寫任何新 agent 定義檔時，body 開頭必須自帶三行——語言硬規則、回報紀律、本機工具紀律。範例見 `agents/code-reviewer.md` 第 9～11 行。那不是裝飾，是補回被抽掉的地基。

## 3. 機制二：Subagent 啟動時「實際拿到什麼」

這條決定「規範疊加」能不能成立，是本 repo 分層設計的命門。

一隻**非 fork 的自訂 subagent**，開場 context **含**：

1. **它自己的 system prompt**（＝你寫的 body）＋ Claude Code 附加的環境資訊
2. **委派訊息**——指揮官派工時寫的那段 prompt
3. **完整的 CLAUDE.md 階層**——`~/.claude/CLAUDE.md`、專案 `CLAUDE.md`、`CLAUDE.local.md`、managed policy。**主對話載入哪些，它就載入哪些**
4. **Git status 快照**（取自母 session 開場；非 git repo 或 `includeGitInstructions: false` 時沒有）
5. **`skills:` 欄位指名 preload 的 skill 全文**
6. **sibling roster**（工具含 `SendMessage` 且有其他具名 agent 時）

**不含**：主對話的對話歷史、已讀過的檔案、output style、主對話的 auto memory、**hook 注入的內容**。

- hook 注入（`SessionStart`／`UserPromptSubmit` 的 `additionalContext`）只進主對話。本 repo 實測：派 general-purpose 與自訂 `code-reviewer` 子代理，各自只看得到 CLAUDE.md 裡寫的指標，看不到 hook 注入的全文。→ 要子代理也遵守的規則，寫進 CLAUDE.md 階層、agent body 或派工 prompt，或用 `SubagentStart` hook 注入。
- **`SubagentStart` 的 `hookSpecificOutput.additionalContext` 會進子代理**（本 repo 實測，Claude Code 2.1.337：注入隨機標記後請子代理引用，general-purpose、Explore、Plan、自訂 `code-reviewer`、fork 五種都在原始回報裡引用到；matcher 比對的 `agent_type` 分別就是這五個名稱）。本 repo 用它注入子代理硬規則，見 `hooks/README.md` §9。純 stdout 會不會注入沒有實測，所以只用 `additionalContext`。
- **子代理可以再派子代理**（官方 `sub-agents`：「By default, a subagent can spawn subagents of its own, up to three layers below the main conversation」），前提是 agent 定義的 `tools` 列了 `Agent`。要禁止：從 `tools` 拿掉 `Agent` 或放進 `disallowedTools`；全域關閉＝環境變數 `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH=1`。

⚠️ **唯二跳過 CLAUDE.md 與 git status 的是內建的 `Explore` 與 `Plan`**，且官方明說「沒有任何 frontmatter 欄位或 per-agent 設定能改變」。派這兩隻時若有規則必須到場（例：「忽略 `vendor/`」），只能寫進派工 prompt。

### 3-1 由此導出的規則位階

| 位階 | 載體 | 遵從率 |
| --- | --- | --- |
| 最高 | agent body（＝ system prompt） | 最高 |
| 中 | `skills:` preload 的內容、CLAUDE.md 階層（走 normal message flow） | 中 |
| 中 | 派工 prompt | 中 |
| 低 | 「請你去讀 XX 檔」——模型可能不讀 | **最低，且是靜默失效** |

**所以：越是不可妥協的規則，越要往上層放。** 常見錯誤是把硬規則寫在一個要模型「自己去讀」的檔案裡，然後困惑為什麼沒生效。

## 4. 機制三：`skills:` 欄位——把個人通用規範「保證送達」

`skills:` 是寫在 **agent 定義檔的 YAML frontmatter** 裡（不是 skill 檔裡，也不是 CLAUDE.md 裡）：

```yaml
---
name: fe-implementer
description: ...
skills:
  - my-vue-conventions   # （示意）個人通用規範，啟動時全文注入
  - my-styling-rules     # （示意）
---
```

官方說明：*The full content of each listed skill is injected into the subagent's context at startup.*

與「body 寫『請 Read `~/.claude/rules/XXX.md`』」的差別：

| 做法 | 可靠度 | 成本 |
| --- | --- | --- |
| body 寫「請 Read XXX」 | **中**——模型可能不讀，且是靜默失效（本 repo 的 `/ko` 核銷表就是為了對抗這件事才發明的） | 一次 tool call |
| `skills:` preload | **高**——啟動時就在 context 裡，沒有「讀了沒」的問題 | 開場即佔 token |

四條要記的細節：

- `skills:` 控制的是**預載**，不是**權限**。沒列的 skill，subagent 執行中仍可用 Skill 工具自行呼叫。
- 要**完全禁止** subagent 用 skill：把 `Skill` 從 `tools` 拿掉，或加進 `disallowedTools`。
- 設了 `disable-model-invocation: true` 的 skill **不能**被 preload（含內建 `/verify`）。
- 列到的 skill 不存在或被停用時，Claude Code **跳過並只寫進 debug log**——不會報錯給你。改名 base skill 後務必實測。

## 5. 機制四：沒有原生的「繼承／覆寫」語意

Claude Code **不會**幫你 merge 兩份 checklist，**不會**判斷哪條規則勝出。它只是把文字堆進同一個 context。

「衝突時專案規範權重最高」這件事，只能靠一條寫在 **system prompt 位階**的裁決規則實現：

```markdown
# 規範優先序（衝突時的裁決規則）
1. 專案規範（本專案 CLAUDE.md、專案 checklist）——最高
2. 個人通用規範（preload 的 base skill）
3. 通用工程常識——最低
衝突時取高位者，並在回報中明寫「第 X 條依專案規範覆寫個人 base 第 Y 條」。
```

**最後一句是關鍵**：沒有「明寫覆寫了哪條」，覆寫就是不可觀察的內部狀態——你永遠分不清它是照專案規範做的，還是根本沒看到衝突。這與 `skills/ko/SKILL.md` 的核銷表是同一個設計哲學：**把不可觀察的內部狀態，逼成可驗證的外部行為。**

## 6. 機制五：Skill vs Subagent 的判準

選錯的人多半是用「這件事重不重要」在選。**正確的判準是「這件事需不需要人在迴圈裡」。**

| 特徵 | 該用 Skill | 該用 Subagent |
| --- | --- | --- |
| 需要使用者看中間產出、來回調整 | ✅ | ❌ 看不到過程，只拿到結論 |
| 主對話既有 context 是資產（剛討論完的決策） | ✅ 直接沿用 | ❌ 全部丟失，要重新交代 |
| 需要「乾淨眼睛」，不能被實作推理慣性污染 | ❌ | ✅ **這是 subagent 唯一不可替代的價值** |
| 產出可一次核銷（報告、測試檔） | 兩者皆可 | ✅ 省主對話 context |
| 要限制工具（唯讀、禁 commit） | ❌ Skill 管不到工具 | ✅ frontmatter `tools`／`disallowedTools` |

**一句話記法**：Subagent 的隔離是為了防污染而付的代價。**不需要防污染的工作，不該付這個代價。**

## 7. 常見誤解更正

| 誤解 | 事實 | 佐證 |
| --- | --- | --- |
| 「subagent 不繼承主對話規範」 | 自訂 subagent **會**載入完整 CLAUDE.md 階層。跳過的只有內建 `Explore`／`Plan` | 官方 *What loads at startup* |
| 「所以語言規則不用寫進 agent body」 | 仍要寫。CLAUDE.md 走 message flow，位階低於被整個換掉的 system prompt（見 §3-1） | 位階差異 |
| 「`AGENTS.md` 會被 Claude Code 載入」 | **不會**，且是靜默失效 | `rules/KNOWN_ISSUES.md` §6（含 10 秒複驗法） |
| 「改 agent 定義要重開 session」 | 改**內容**會熱載入。只有「該 scope 的 `agents/` 資料夾是 session 開始**之後**才建立」那次要重開 | `rules/MODEL_DISPATCH.md` §3-1 |
| 「Skill 寫好模型就一定會叫」 | Skill 是**按需**載入，靠 description 比對，是機率性的。要**保證**到場，只有三條路：agent frontmatter `skills:` preload／使用者打 `/<名>`／寫進 CLAUDE.md 路由表或 `/ko` 步驟 | §1、§4 |

## 8. 給弱模型的判準示範

- ✅ 正例：一條「所有 API 呼叫走 BFF」的硬規則要讓審查員遵守 → 寫進 `agents/code-reviewer.md` body（system prompt 位階），或寫進被 preload 的 base skill。
- ❌ 反例：把同一條規則寫進 `docs/` 某個檔，然後在 agent body 寫「請參考 docs/XXX.md」——模型可能不讀，你會得到靜默失效。
- ❌ 反例：因為「切版很重要」就把切版做成 subagent——重要性不是判準（§6），切版需要人在迴圈裡，做成 subagent 等於付了隔離的代價卻沒有收益。
- ❌ 反例：把大量參考資料塞進 `~/.claude/CLAUDE.md` 求保險——那是每個 session 都付的固定成本，會稀釋真正硬規則的注意力。

## 9. FAQ（實際問過的問題與結論）

> 這一節收錄使用者在設計本 repo 架構時實際問過的問題與查證結論。
> 規則：**每則都要寫「結論」與「為什麼」**——只有結論的 FAQ，下次還是會被推翻重問。

### Q1. skill 放在 `~/.claude/skills/`，新 session 會自動知道要呼叫它嗎？

**不會保證。** Skill 是**按需**載入，靠模型比對 `description` 決定要不要叫——這是機率性的，且專案裡共用 skill 一多，誤判機率上升。所以「必讀」需求不能指望自動觸發。

保證到場只有三條路：

| 路徑 | 適用對象 | 保證度 |
| --- | --- | --- |
| agent frontmatter `skills:` preload（§4） | **只有 subagent** | 100% |
| 使用者親自打 `/<名>` | 主對話 | 100%（但要記得打） |
| 寫進「一定會載入」的地方——專案 CLAUDE.md 路由表／`/ko` 步驟 | 主對話 | 高（是規則，不是猜測） |

**候選做法（尚未定案）＝後兩層分工**：

- **專案 `CLAUDE.md` 路由表**寫**觸發條件**：「切版 → 先叫切版 skill；寫商邏 → 先叫商邏 skill」。
- **`/ko` 核銷表**加一列**路由確認**：「本專案技術棧＝Vue/Nuxt → 本次掛 `my-vue-conventions` ＋ `my-styling-rules`」（skill 名稱為示意）。

⚠️ **陷阱：不要在 `/ko` 就把 base skill 全文讀進來。**
那等於把 Skill 退化成 CLAUDE.md——變成每個 session 都付的固定成本，永遠佔著 context、稀釋硬規則的注意力，精準拆分的意義就沒了。**ko 只確認「路由」（哪幾份適用），內容等進入該工站時才載入。**

### Q2. review 該不該換一個跟實作者不同的模型？

**該換，但收益的來源常被搞錯。** 換模型 review 的收益按大小排序：

| 收益來源 | 佔比 | 靠什麼拿到 |
| --- | --- | --- |
| ① **乾淨 context**——不被實作推理慣性污染 | **絕大部分** | **subagent 隔離，與型號完全無關** |
| ② 與實作者不同型號——盲點分布不同 | 邊際 | 型號選擇 |
| ③ 型號更強 | **最小**——checklist 勾稽要的是「細心與服從」，不是推理深度 | 型號選擇 |

**結論**：review 品質好，主因是「它是一隻乾淨的 subagent」，不是它用了哪個高階型號。網路文章推薦某型號時，通常沒把 ① 和 ③ 拆開講，會讓人把 ① 的功勞記到 ③ 頭上。

### Q3. review agent 該用哪個型號與 effort？

**結論（實測定案）**：日常 checklist 勾稽＝**`opus` ＋ `effort: medium`**。同一批 diff 實跑比對，Opus medium 的勾稽表現優於 Fable medium。

推導過程留底，因為判準比結論更耐用：

**第一步：先砍掉 effort 錯的選項。**
`low` 對這個任務是錯的，**不論哪個型號**。checklist 勾稽的主要失敗模式就是「跳項、沒查就填 ✅」，而 `low` 正好放大它——`code-reviewer` 整份 body 的設計（物證要求、四種判定、N-A 也要理由）都在對抗這個模式，用 `low` 等於一邊設防一邊拆牆。所以 `fable low` 一開始就出局。

**第二步：剩下的用實測分，不用推測。**
`fable medium` vs `opus medium` 誰比較細心——**沒有可靠的公開比較數據**，所以不推測，直接測。成本極低：型號是 frontmatter 一行、會熱載入（§7），拿**同一批 diff** 各跑一次比對即可。

**比對重點不是「誰講得多」，而是三件事**（下次換型號也照這三條測）：

1. 有沒有**漏項**——少勾了 checklist 的哪幾條
2. **物證**是否具體到 `檔案:行號`，還是含糊帶過
3. `？` 標得是否誠實——該標不確定的，有沒有硬填 ✅

**附帶好處**：選 opus 讓 `rules/MODEL_DISPATCH.md` §2 不必為了 fable 開「常駐派工」的例外，Fable「僅限升級路徑最後一階」的原則得以保持完整。

**升級路徑**：遇到硬核模組（複雜演算法／資安加密／並行處理）時，派工當下在參數帶 `fable`＋`high`，只影響那一次、不改定義檔——觸發條件、配套紀律與舊版 Claude Code 的做法詳 `rules/MODEL_DISPATCH.md` §3-1；型號與 effort 的解析順序詳同檔 §2。

## 10. Plugin 能裝什麼、不能裝什麼

官方出處：`code.claude.com/docs/en/plugins`、`/plugins/manifest-reference`、`/plugins/loading`、`/hooks`、`/plugins/host-marketplace`。

| 項目 | 事實 | 對本 repo 的意涵 |
| --- | --- | --- |
| 能裝的元件 | skills、agents、hooks、commands、MCP、LSP、output styles 等 | — |
| 不能裝的 | **settings**；plugin 根目錄的 `CLAUDE.md` **不會載入 context**（validate 會警告） | 核心 `rules/` 與個人層 `@import` 不能靠 plugin 佈署；常駐指示只能走 skill 或 SessionStart hook 的 `additionalContext`（而 hook 注入不進 subagent，見 §3） |
| 命名空間 | 元件一律加前綴：skill `x` → `/<plugin 名>:x` | 打包成 plugin 會讓所有 slash command 改名 |
| plugin hook | 用 `${CLAUDE_PLUGIN_ROOT}` 引用腳本；和使用者層、專案層 hooks **合併**執行 | — |
| 本機路徑 marketplace／`--plugin-dir` | 原地載入、不複製；改完 `/reload-plugins` 或下個 session 生效。從遠端安裝則複製到 `~/.claude/plugins/cache/<marketplace>/<plugin>/<version>/` | 自己開發中的 plugin 用本機路徑裝，改了不必重裝 |
| 新機自動安裝 | 使用者層 `~/.claude/settings.json` 寫 `extraKnownMarketplaces`＋`enabledPlugins`（`"<名>@<marketplace>": true`），新機開 session 後會背景 clone marketplace 並下載。**專案層宣告的不會自動抓**，每位協作者要自己 `claude plugin install … --scope project` | 個人 plugin 清單可以宣告式管理；團隊 plugin 仍要各自安裝 |
| agent 的 `skills:` 預載 plugin skill | **官方查不到**能不能預載、要不要帶命名空間（範例只有無前綴名稱）。列出的 skill 不存在＝跳過並寫 debug log，不報錯（§4） | 動手前先實測一次；不行就改成在 agent body 指示用 Skill 工具呼叫（官方明寫子代理可呼叫未列出的 project、user、plugin skill） |

## 變更紀錄

| 日期 | 異動 |
| --- | --- |
| 2026-11-20 | §1 Hook 列更正：`SessionStart`／`UserPromptSubmit` 會注入主對話，但不進 subagent；§3「不含」補 hook 注入內容與子代理巢狀派工規則；新增 §10 plugin 能裝什麼（官方 plugins 系列文件查證）。緣起：公開化 checklist 長期資訊搬家。 |
| 2026-08-19 | §9 Q3 依實測結果改寫：`code-reviewer` 定案為 `opus`＋`medium`（同批 diff 比對優於 fable medium），並補上硬核模組的升級路徑與「model 可逐次覆寫、effort 不可」的不對稱性。 |
| 2026-08-19 | 新增 §9 FAQ（skill 自動觸發的保證路徑、review 換型號的收益來源拆解、fable vs opus 的 A/B 測法）。 |
| 2026-08-19 | 建檔。緣起：規劃「工站化 agent ＋ 個人／專案規範疊加」架構時，發現分層決策的依據散在對話裡沒有落檔。內容為官方 `sub-agents` 文件查證（v2.1.226）＋ 本 repo 實測。同時更正 `MODEL_DISPATCH.md` §3 對「subagent 不繼承規範」的錯誤理由。 |
| 2026-11-24 | 內文日期瘦身（CODING_STYLE §6-1）：修改足跡標籤（〔…立／增訂／定〕）刪除；正反例與實證留事件、刪日期；查證錨點留出處與版本號、刪日期；只剩歷史的子句刪除。 |
| 2026-11-30 | 保鮮掃描修正：code-reviewer 的升級路徑改成派工時帶 `fable`＋`high`（Agent 工具已有 `effort` 參數），細節指向 `rules/MODEL_DISPATCH.md` §2、§3-1。 |
| 2026-12-11 | 表格 Hook 列補「要注入 subagent 用 SubagentStart 的 additionalContext」；§3 補 SubagentStart 實測（五種子代理都注入得到）與指標 `hooks/README.md` §9。緣起：事前驗屍第二週派工（H2、L3）。 |
