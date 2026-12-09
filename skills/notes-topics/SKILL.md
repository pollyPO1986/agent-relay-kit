---
name: notes-topics
description: 筆記 profile：完整結構——一議題一檔、改狀態不搬家、每個資料夾一句邊界。INDEX（roadmap＋點時現況）＋Product／Sprint 雙 backlog＋topics/（決策、技術選型、規劃，ADR 格式、靠 status 退場）＋history/（每次收批一檔）。適合要做 Phase／Milestone／Sprint 規劃、需要留下決策紀錄的專案。專案層 setup:notes_profile=notes-topics 時，落帳、收尾、保鮮掃描照本檔契約。
---

# notes-topics — 一議題一檔的完整筆記結構

> **這份 skill 是什麼**：筆記 profile 之一，取代舊版 full 結構。
> **它要治的病**：舊結構的檔案會搬家（plan → decisions → archive 三次）、資料夾沒有邊界，造成漏做、散落、雜訊、舊檔無法退場。
> **軸心三句**：①一議題一檔 ②改狀態不搬家 ③每個資料夾一句邊界。
> 契約欄位定義與不變式在 `rules/NOTES_ARCHITECTURE.md`；`HANDOFF.md` 格式在 `rules/COLLABORATION_PROTOCOLS.md` §3。本檔只回答契約欄位、給骨架範本，不重寫那些規則。

## 契約

| # | 欄位 | 答案 |
| --- | --- | --- |
| 1 | 四類筆記候選各寫去哪 | 定案→`topics/`（新議題開新檔；既有議題改檔頭 `status`＋填「決定」節）；踩坑→`README.md`「專案專屬慣例」節（只本批適用的進 `HANDOFF.md`「警語」；跨專案的升 agent-relay-kit `rules/`）；狀態變更→`SPRINT_BACKLOG_TODO.md` 就地標 ✅＋一行證據（不在 sprint 的項目改 `PRODUCT_BACKLOG_TODO.md`）；新待辦→`PRODUCT_BACKLOG_TODO.md` 依 Phase／Milestone 分組加列 |
| 2 | 狀態權威檔 | `PRODUCT_BACKLOG_TODO.md`（檔尾「變更紀錄」表＝保鮮掃描的比對錨點）；開 sprint 時被剪進 `SPRINT_BACKLOG_TODO.md` 的項目，在 sprint 期間以 sprint 檔為準（項目同一時間只住一個檔，不存在兩邊衝突） |
| 3 | 點時現況住哪＋重生配方 | `INDEX.md`「現況」段；配方原樣抄在該段段頂（見下方 INDEX 範本） |
| 4 | 退役留底區 | `history/`（執行完的流水帳）；議題退場**不搬檔**，改 `status: superseded｜abandoned`＋一行 `reason`，檔留在 `topics/` |
| 5 | 初始骨架 | `README.md`、`INDEX.md`、`PRODUCT_BACKLOG_TODO.md`、`SPRINT_BACKLOG_TODO.md`（＋`/setup` 建的 `HANDOFF.md`，**刪「待辦」段**）；`topics/`、`history/` 第一次用到才建 |
| 6 | 收尾歸檔動作 | 見下方「收尾歸檔動作」 |
| 7 | 人的入口檔 | `README.md` |
| 8 | 保鮮掃描範圍 | 現役＝`README.md`、`INDEX.md`（現況段除外）、雙 backlog、`topics/` 內 `status: proposed｜accepted` 的檔；排除＝`history/` 整夾、`HANDOFF.md`、`topics/` 內 `superseded｜abandoned` 的檔、各檔變更紀錄表 |

## 結構與邊界

```text
<project>-note/
├── README.md                 地圖＋命名規則（第一節）＋每個資料夾一句邊界＋專案專屬慣例
├── HANDOFF.md                換窗（協定 §3）
├── INDEX.md                  roadmap（Phase>Milestone）＋點時現況（含重生配方）；協定 §2 壓縮儀式說的「主檔」＝本檔
├── PRODUCT_BACKLOG_TODO.md   全量待辦＝狀態唯一權威
├── SPRINT_BACKLOG_TODO.md    當前衝刺（~30 行級，日常工作面）
├── topics/                   一議題一檔；kind＝decision｜tech-selection｜plan；永不搬家
└── history/                  執行完的留底：每次 sprint／milestone 收批一檔
```

**每個資料夾一句邊界**（原句抄進 README，判斷「這段寫去哪」時照這三句）：

- `topics/`＝要做決定的題目，不放做了什麼。
- `history/`＝做過什麼，不放還在議的。
- `INDEX.md`＝現在在哪、要去哪，不放原因與過程。

**沒有的東西**（看到有人要建，就是走回舊結構）：`decisions/`、`archive/`、根目錄 `_PLAN.md`、INDEX 的踩坑速查與 takeaway 段。

## 命名規則

| 對象 | 規則 | 例 |
| --- | --- | --- |
| Phase | `phase-<n>-<主題>` | `phase-1-ssr-rebuild` |
| Milestone | 字母軸（A、B、C…），不回收 | milestone F |
| Sprint | `<milestone字母>-S<n>`，事件驅動、非硬 timebox | `A-S2`（示意：milestone A 的第 2 個 sprint） |
| 議題檔 | `topics/<UPPER_SNAKE>.md`，**不帶日期**（日期在檔頭） | `topics/CART_STATE_SOURCE.md` |
| 收批檔 | `history/<sprint-id 或 milestone>-<kebab-slug>.md` | `history/A-S2-header-a11y.md`（示意） |

## 骨架範本（`/setup` 建完 `HANDOFF.md` 後照做；一次 session 完成）

1. **`README.md`**：

   ```markdown
   # <project>-note
   > 筆記 profile＝notes-topics（結構權威見該 skill；契約見 agent-relay-kit `rules/NOTES_ARCHITECTURE.md`）

   ## 命名規則
   <抄本 skill「命名規則」表>

   ## 檔案地圖與邊界
   <抄本 skill「結構與邊界」的樹＋三句邊界>

   ## 專案專屬慣例
   - （暫空；踩坑類筆記候選寫這裡）
   ```

2. **`INDEX.md`**：兩段。①roadmap：先向使用者提案 Phase>Milestone 初版，拍板後畫 mermaid ②現況：段頂原樣抄入下方重生配方，內容先寫「（待第一次重生）」。
   **現況重生配方（原樣抄進現況段段頂）**：
   > 本段＝point-in-time 快照，平時不維護；只在 milestone 收尾或對外回報前「重生」。
   > 重生步驟：① 讀 `PRODUCT_BACKLOG_TODO.md` 全檔（含變更紀錄中晚於本段日期的列）＋`topics/` 內 `decided` 晚於該日期的檔、`history/` 內晚於該日期的檔；
   > ② 依本段既有小節結構重寫，每個宣稱附證據（commit hash 或檔案:行號），不確定的標「待查」、不腦補；
   > ③ 標題日期改為重生當日；④ 只動本段、不動本檔其他段。
3. **`PRODUCT_BACKLOG_TODO.md`**：檔頂宣告「本檔＝狀態唯一權威；其他檔狀態與本檔衝突以本檔為準（協定 §1 規則 2）」＋依 Phase 分組列項（🟢 待做／🔒 被擋／✅ 完成）＋檔尾「變更紀錄」表（`| 日期 | 變更 |`）。
4. **`SPRINT_BACKLOG_TODO.md`**：檔頂一行「換窗見 `HANDOFF.md`」＋sprint 目標一句話＋項目清單（從 product backlog **剪下**，不是複製）。
5. 回報使用者檔案清單，請其確認 Phase 劃分與第一個 sprint 範圍後才開工。

**議題檔範本**（`topics/<UPPER_SNAKE>.md`，第一次有議題時建）：

```markdown
---
kind: decision            # decision｜tech-selection｜plan
status: proposed          # proposed｜accepted｜superseded｜abandoned
opened: 2026-11-12
decided:                  # 定案日；proposed 時留空
superseded_by:            # 被取代時填新議題檔名
reason:                   # superseded／abandoned 時寫一行原因
---
# <議題名稱>

## 背景
## 選項與取捨
## 決定
## 後果
```

**收批檔範本**（`history/<id>-<slug>.md`，第一次收批時建）：

```markdown
# <sprint-id 或 milestone>：<一句話目標>（<開始日>～<結束日>）

## 流水帳
- <日期>：<做了什麼，附 commit hash>

## Takeaway（milestone 收批才寫，5～10 行）
- <下次會做不同的事>
```

## 收尾歸檔動作

- **開 sprint**：從 product backlog **剪下**本批項目到 sprint 檔＋寫目標一句話。
- **平時**：完成項就地標 ✅＋一行證據；定案當下就改議題檔 `status`／填「決定」節，不等收尾。
- **推翻已定案的議題**（`status: accepted` 的檔）：**不改寫**它的「決定」節。新開一個議題檔寫新決定；舊檔改 `status: superseded`，填 `superseded_by: <新檔名>` 和一行 `reason`。還在 `proposed` 的議題，直接改寫即可。
- **找既有議題**：寫定案前先 `ls topics/`，並 grep 議題關鍵字；有對應的檔就改它，沒有才開新檔。
- **關 sprint**：
  1. 本批流水帳與完成紀錄寫進 `history/<sprint-id>-<slug>.md`。
  2. 未完項**剪下**退回 product backlog，sprint 檔清空等下一批。
  3. 重寫 `HANDOFF.md` 人工段＋戳記（協定 §3）。
  4. 同步掃描（協定 §1 規則 2）。
- **關 milestone** 加做：
  1. takeaway 寫進該 milestone 的 history 檔（不寫 INDEX）。
  2. 依配方重生 INDEX 現況。
  3. 檢查 `topics/` 裡還是 `proposed` 的議題：已經沒人在議的，改 `abandoned`＋reason。

## 判準

- ✅ 正例：決定把購物車狀態改成以 server 為準 → `topics/CART_STATE_SOURCE.md` 的 `status` 從 proposed 改 accepted、填 `decided`、寫「決定」與「後果」節；檔案不移動。
- ❌ 反例：議題定案後把檔案搬到別的資料夾，或在檔名加日期——這正是舊結構「搬家三次」的病。
- ❌ 反例：在 `topics/` 議題檔裡寫「今天改了哪三個元件」——那是做了什麼，屬於 `history/`。

## 變更紀錄

| 日期 | 變更 |
| --- | --- |
| 2026-11-12 | 新建（筆記 profile 化那一批）：依 2026-11-04 grill 定案的 notes-topics 設計寫成 profile。當時尚無專案實際使用，排定由作者的一個個人專案先驗證。 |
| 2026-11-24 | 內文日期瘦身（CODING_STYLE §6-1）：修改足跡標籤（〔…立／增訂／定〕）刪除；正反例與實證留事件、刪日期；查證錨點留出處與版本號、刪日期；只剩歷史的子句刪除。 |
| 2026-12-03 | 改名：repo 名 `claude-workflow` → `agent-relay-kit`（內文全改；變更紀錄表保留舊名，那是歷史）。 |
| 2026-12-07 | 公開化去識別：作者專案的真實代號、檔名、路徑換成虛構或泛稱，外部 commit 編號改佔位，職場稱謂改中性說法（原則與正反例不變）。 |
| 2026-12-09 | 變更紀錄舊列的內部批次代號與驗證專案名改泛稱（公開前一次性例外）。 |
