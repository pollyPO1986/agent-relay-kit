---
name: notes-lite
description: 筆記 profile：最小結構——筆記目錄只有一個 HANDOFF.md（換窗人工段＋待辦段＋自動快照段），不建 backlog、INDEX、議題檔。適合個人小專案、剛起步、還不確定要不要完整架構的專案；待辦段累積到 20 條以上時考慮換 profile。專案層 setup:notes_profile=notes-lite 時，落帳、收尾、保鮮掃描照本檔契約。
---

# notes-lite — 只有 HANDOFF 的筆記結構

> **這份 skill 是什麼**：筆記 profile 之一。整個筆記目錄只有 `HANDOFF.md`，所有筆記候選都寫在這一檔的不同段。
> 契約欄位定義與不變式在 `rules/NOTES_ARCHITECTURE.md`；`HANDOFF.md` 的格式與硬規則（人工段 ≤ 40 行、戳記、標記行）在 `rules/COLLABORATION_PROTOCOLS.md` §3。本檔只回答契約欄位、不重寫那些規則。

## 契約

| # | 欄位 | 答案 |
| --- | --- | --- |
| 1 | 四類筆記候選各寫去哪 | 定案→人工段「現況」一行，會影響下一批做法的另加一條「警語」；踩坑→人工段「警語」（只放本批適用的，長期慣例升制度檔，歸屬判準見 `MAINTENANCE_AND_LETTER.md` §一-2）；狀態變更→「待辦」段勾選＋一行證據（commit hash 或檔案:行號）；新待辦→「待辦」段加一條 |
| 2 | 狀態權威檔 | `HANDOFF.md`「待辦」段（`handoff:todo` 兩標記之間） |
| 3 | 點時現況住哪＋重生配方 | `HANDOFF.md` 人工段「現況（<日期>）」；不另設重生配方，每次收尾重寫人工段就是重生 |
| 4 | 退役留底區 | 無——被擠出人工段、或已勾選且超過一批的待辦，直接刪（要留底的請換 profile） |
| 5 | 初始骨架 | 只建 `HANDOFF.md`（照範本 `templates/HANDOFF.template.md`，**保留「待辦」段**）；不建其他檔 |
| 6 | 收尾歸檔動作 | 見下方「收尾歸檔動作」 |
| 7 | 人的入口檔 | `HANDOFF.md`（沒有 README） |
| 8 | 保鮮掃描範圍 | 現役＝無（只有一個 HANDOFF，每次收尾都重寫）；排除＝`HANDOFF.md`。`/audit-workflow notes` 對 notes-lite 專案回報「notes-lite 無現役掃描範圍」後略過 |

## 骨架範本

`/setup` 建 `HANDOFF.md` 時照範本 `templates/HANDOFF.template.md` 建，戳記寫 `profile=notes-lite`，**保留**「待辦」段。建完就結束，不需要再問使用者任何事。

## 收尾歸檔動作

1. 已勾選 `- [x]` 的待辦：本批勾的留著（讓下一個 session 看到剛做完什麼），上一批以前勾的刪掉。
2. 重寫人工段（現況／下一步／必讀／警語），被擠出去的內容直接刪。
3. **換 profile 的訊號**：「待辦」段未勾選的 `- [ ]` ≥ 20 條，或你發現同一件事要在警語反覆寫——在回覆裡提議換成 `notes-topics`（打 `/setup` 改 profile），**只提議、不代做**。

## 判準

- ✅ 正例：subagent 回報「筆記候選：定案＝無；踩坑＝無；狀態變更＝`<待辦項編號>` 完成（commit abc123）；新待辦＝header 缺 a11y 標籤」→ 指揮官勾「待辦」段該項並附 commit、加一條新待辦；回覆寫「📝 已更新筆記 → `<待辦項編號>` 完成、新增 1 條待辦」。
- ❌ 反例：怕資訊遺失，在 HANDOFF 底下另開「歷史」段堆舊紀錄——notes-lite 沒有留底區是刻意的；需要留底＝換 profile。

## 變更紀錄

| 日期 | 變更 |
| --- | --- |
| 2026-11-12 | 新建（筆記 profile 化那一批）：收攏原散落在 SESSION_LOOP §4 lite 欄、協定 §3 待辦段、`/setup` 第 3 步的 lite 模式規則。 |
| 2026-11-24 | HANDOFF 建檔改指範本 `templates/HANDOFF.template.md`（骨架從 COLLAB §3 搬出）。 |
| 2026-12-07 | 公開化去識別：作者專案的真實代號、檔名、路徑換成虛構或泛稱，外部 commit 編號改佔位，職場稱謂改中性說法（原則與正反例不變）。 |
| 2026-12-09 | 變更紀錄舊列的內部批次代號改泛稱（公開前一次性例外）。 |
