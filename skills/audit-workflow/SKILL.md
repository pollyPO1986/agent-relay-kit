---
name: audit-workflow
description: 三層文件保鮮掃描（freshness audit）——對個人工作流制度（agent-relay-kit）＋專案外部開發筆記＋專案 repo docs 建事實清單、物證驗證、分級回報過期資訊；未經使用者拍板禁止修改。可帶 scope 引數（workflow／notes／docs），不帶＝三層全掃。milestone 收尾、換 phase、大改 harness、大規模改名／重構後使用。
---

# /audit-workflow — 三層文件保鮮掃描（防文件與現實脫節）

> **這份 skill 是什麼**：把「文件過期資訊掃描」封裝成弱模型可重複執行的儀式，射程三層：
> ① `workflow`＝agent-relay-kit（個人工作流制度）② `notes`＝該專案外部開發筆記 ③ `docs`＝該專案主 repo `CLAUDE.md`＋`docs/`。
> 核心設計＝**不信文件、信實測**＋**只掃「宣稱現況」的內容**（保鮮三分類，見下）。
> **預設唯讀**——掃描→回報→停；未經使用者拍板，禁止修改任何檔案。
> 母本在 `agent-relay-kit/skills/audit-workflow/`（symlink 佈署到 `~/.claude/skills/`，跨專案生效）。

## 保鮮三分類（掃描邊界的地基——先分類、再掃描）

| 等級 | 定義 | 怎麼認（預設規則、不逐段標記） | 本 skill 怎麼對待 |
|---|---|---|---|
| **①即時級** | 宣稱「現況」的內容：狀態權威檔、速查節、操作指令、檔案路徑、npm script 名、checklist 條目、路由表 | 不屬②③的正文＝預設即時 | **唯一掃描對象** |
| **②快照級** | 標日期的點時快照：現況總覽、`HANDOFF.md` 人工段、fact sheet | 段首帶日期標題 | **跳過**——標日期＝宣告允許過期，靠各自「重生配方」按事件重生，不歸本 skill 管 |
| **③歷史級** | 變更紀錄表、archive、帶日期的 session 紀事、decisions 的落地紀錄段 | 檔尾表格／archive 路徑／dated 條目 | **排除、永不回寫** |

判準一句話：**「這段文字宣稱的是『現況』嗎？」**——宣稱現況且與現實不符＝過期；歷史紀錄引用舊名／舊事＝正常、不是過期。

## scope 引數與觸發時機

`/audit-workflow`＝三層全掃；可帶**一個或多個** scope（空白分隔）：`/audit-workflow notes`＝只掃外部筆記、`/audit-workflow notes workflow`＝掃列出的兩層。**只掃指定層、不得自行擴大範圍**（要全掃＝不帶引數）。
**順序**：同一輪內各層互相獨立、無硬性順序（事實清單與物證來自 ledger／git／fs，非被掃檔案本身）；**分多輪跑時建議 `notes` 先於 `docs`**——decisions／backlog 是 docs 層對照來源之一，上游先淨化、下游噪音少；`workflow` 物證獨立、順序不拘。

| 時機 | 最小 scope |
|---|---|
| milestone 收尾／換 phase 的收尾日 | 全掃 |
| 大改 harness（settings、hooks、skills、symlink）之後 | `workflow` |
| 大規模改名／重構／筆記架構遷移之後 | `notes`＋`docs` |
| 外部事實大變動（接真後端、依賴大升級）之後 | `docs` |
| 使用者直接打 `/audit-workflow [scope]` | 依引數 |

## 執行步驟（依序、不可跳步）

### 0. 語言與角色宣告

- 回覆語言照全域個人層 `_global.md` 的「語言硬規則」。
- 本 skill 全程唯讀。修復屬拍板後的另一段工作（步驟 6），不可提前。

### 1. 定錨：找各層上次掃描日

先取筆記位置：跑 `bash <本 skill 目錄>/../../tools/machine-paths.sh get notes_dir.<專案名>`（`<本 skill 目錄>`＝載入本 skill 時給的 base directory；本機設定檔的說明見工具包 `templates/agent-relay-kit.local.template`）；再 Read 個人層 `~/.claude/personal/<專案名>.md` 的 `setup:notes_profile`（筆記 profile），然後 Read 該 `notes-<名>` skill 的「契約」表。筆記位置沒有輸出或 profile 缺＝回報缺項「本機設定檔沒有筆記路徑，或個人層沒有 profile」、建議打 `/setup`，`notes` 層停掃（其他層照跑）。
接著 Read profile 契約第 2 欄的狀態權威檔（例：notes-topics＝`PRODUCT_BACKLOG_TODO.md`）檔尾變更紀錄表，找最近的「保鮮掃描」列（列內標 scope）——**各層以「上次涵蓋該層」的那筆日期為起點**（上次只掃 workflow，則 notes/docs 要往前找更早的錨或全量）。找不到＝該層首次、全量掃描。狀態權威檔沒有變更紀錄表（例：notes-lite 的狀態權威檔是 `HANDOFF.md`「待辦」段）或個人層沒有筆記設定＝沒有錨，每一層都全量掃描。

### 2. 建事實清單（fact sheet）

讀「晚於起點日」的新事實來源：

1. 狀態權威檔（profile 第 2 欄）的變更紀錄列＋`HANDOFF.md` 人工段
2. `git -C <agent-relay-kit> log --since=<起點日> --oneline`＋該專案主 repo 同款
3. profile 第 1 欄「定案」目的地內晚於起點日的檔案（例：notes-topics＝`topics/` 內 `decided` 晚於起點日的檔）

抽出「可機械比對的事實」逐條列出：檔名／路徑改動、版本鎖變動、定案與反轉、已完成事項、新增制度。每條一行、附出處。

### 3. 物證基準（不信文件信實測，per scope）

- **workflow**：`ls -la` 主 repo root `CLAUDE.md` 與 `.claude/`（真檔／symlink 指向）；Read `~/.claude/settings.json`（ask 條數、Read 允許規則、hooks 路徑）；`ls -la ~/.claude/agent-relay-rules ~/.claude/agent-relay-hooks`（指向本 repo）；`diff` 鏡像檔（`MAINTENANCE_AND_LETTER.md` §一-4 清單）；跑 `<agent-relay-kit>/hooks/secret-scan-session.sh --all`（settings 明文機密全掃，命中照 `rules/KNOWN_ISSUES.md` §1 該條處置，回報只列位置不列值）。
- **notes／docs**：事實清單與掃描中出現的檔名、路徑 → 逐一 `ls` 驗存在；npm script 名 → 對主 repo `package.json`；文件對程式行為的可疑宣稱 → `grep` 原始碼驗證。

### 4. 逐檔比對（manifest；可派 subagent 分攤，派工規則見 `rules/MODEL_DISPATCH.md`）

| scope | 掃描範圍 | 排除（②③級，勿掃勿修） |
|---|---|---|
| `workflow` | agent-relay-kit 全部文件（`rules/`、`docs/`、`skills/`、`agents/`、`hooks/`、`templates/`、`tools/` 的檔頭註解、`README.md`、`README.en.md`、`bootstrap.sh` 註解、`user-settings-fragment.json`）＋主 repo `CLAUDE.md` 與 `docs/` 的指標行＋memory `MEMORY.md` 索引行 | 各檔變更紀錄表 |
| `notes` | 專案 profile 契約第 8 欄的「現役」；第 8 欄缺省＝筆記目錄全部檔；寫「無」（如 notes-lite）＝回報「本 profile 無現役掃描範圍」後略過本層 | profile 第 8 欄的「排除」＋各檔變更紀錄表 |
| `docs` | 該專案主 repo `CLAUDE.md`＋`docs/` 全檔 | 各檔變更紀錄表、已標「歷史」的節（如 migration-notes.md §4/§5） |

找**四類問題**：①與事實清單衝突的敘述 ②引用不存在的路徑／指令／節次（可疑就 `ls`／`grep` 驗證）③已完成事項仍掛「待辦／待驗」④**雙源**——同一知識在兩處以上完整敘述（正確形態＝一處權威＋他處指標）。

### 4-1. memory 對照制度（`workflow` scope 固定一步；只提案、不自己寫進制度）

目的＝攔住「memory 累積長內文、制度沒跟上」的雙源分裂（緣起：一次 memory 稽核發現 52 個內容檔只有 27 個是指標檔，另有 3 檔與制度矛盾）。

1. Read `~/.claude/projects/<專案目錄名>/memory/` **全部**檔案（含 `MEMORY.md` 索引）。專案目錄名＝主 repo 絕對路徑把非英數字元（`/`、`_`、`.` 等）都換成 `-`（如 `-Users-me-Works-my-app`）。
2. 每檔分**四類**之一：①跨專案協作判斷（commit／換窗／派工／授權）②工具踩坑（harness、CLI、hooks）③專案事實（架構、版本鎖、命名）④個人偏好。
3. 逐條對制度檔 `grep` 核心關鍵字，標三態：**已涵蓋**（制度有同義規則、memory 可改指標）／**部分**（制度有但少一句）／**缺**（制度無）。對照目標依類別：①→`rules/COLLABORATION_PROTOCOLS.md`、`MODEL_DISPATCH.md`、`JUDGMENT_RUBRICS.md`；②→`rules/KNOWN_ISSUES.md`、`LOCAL_TOOLBOX.md`、`TESTING.md`；③→該專案的 `project-facts.md`（位置見 `rules/MAINTENANCE_AND_LETTER.md` §一-2）；④→全域個人層 `~/.claude/personal/_global.md`、專案個人層 `~/.claude/personal/<專案名>.md`。
4. **缺**與**部分**的項目列成提案（memory 檔名＋要點＋建議落點檔:節），進步驟 5 回報；**禁止自己寫進制度檔**（寫進去＝步驟 6 拍板後的事）。
5. 內文**超過 15 行**的 memory 檔（去掉 frontmatter 後計）一律列為「應升格或改指標」候選；與制度**敘述相反**的 memory 檔列「確定過期」。
6. 本步驟唯讀：不改 memory、不改制度。

### 5. 分級回報（回報完即停，等拍板）

```markdown
## 保鮮掃描回報（scope：<本次涵蓋層>；比對起點：workflow=<日期>/notes=<日期>/docs=<日期>）
### 確定過期（與事實清單衝突、或實測不存在）
| scope | 檔案:行號 | 過期引句（≤30 字） | 現實（附佐證） | 機械可驗？ | 修法分級 🟢🟡🔴 |
### 存疑（需使用者裁量）
| scope | 檔案:行號 | 內容 | 裁量點 |
### 已掃、無發現：<檔案清單（證明掃過）>
### memory 對照（workflow scope 才有）：已涵蓋 N／部分 N／缺 N——「缺」逐條列提案（memory 檔:要點→建議落哪個制度檔哪一節）；「應升格或改指標」候選＝超過 15 行的 memory 內文檔清單
```

每條「確定過期」都要附 `ls`／`grep`／`diff`／Read 的佐證；寫不出佐證的不列確定過期，改列「存疑」。

修法分級依 `rules/MAINTENANCE_AND_LETTER.md` §一-1；🔴 項只能列出、不可代修。「機械可驗？」欄＝該項是否純靠 `ls`／`grep`／`diff` 即可判定（其中多數可由檔尾那支工具先掃掉）。

### 6. 拍板後才做：修復＋落帳

- 只修使用者點頭的項目；🔴 項需當次逐字授權；`docs` 層修完＝未 commit diff、**停在 staging 前**由使用者 review。
- 修完驗證：舊字串 grep 歸零（歷史紀錄除外）、鏡像檔 diff 歸零、JSON/YAML 格式合法。
- 落帳：在該專案的**狀態權威檔**（profile 契約第 2 欄，步驟 1 定錨讀的同一個檔）的變更紀錄表**加「保鮮掃描」列**（**必含：本次 scope＋各類發現數＋其中機械可驗 N 項**；＝下次掃描的錨點，漏寫下次就會全量重掃）＋提醒使用者 commit agent-relay-kit。例：notes-topics 的狀態權威檔是 `PRODUCT_BACKLOG_TODO.md`。
  - **不落帳的兩種情況**：①狀態權威檔沒有變更紀錄表（例：notes-lite，它沒有留底區）②個人層沒有筆記設定（步驟 1 已回報缺項）。這時回報裡明講「這個專案沒有落帳位置，下次會全量重掃」，不要自己找別的檔寫。
  - **輪次命名＝「保鮮第 N 輪」**（N 接續上一列；報告留底資料夾＝`freshness-round<N>-<YYYYMMDD>/`）。**不用 `R<N>`**——會與 phase 代號 `phase-R*` 撞名（變更紀錄裡 R3～R7 的舊列屬歷史、不回改）。

## 🛠️ 機械檢查工具（Phase 2 已落地）

掃描前（或日常想快篩時）先跑一次，把「機械可驗」那類先掃掉，人只判語意：

```bash
node tools/checkDocRefs.mjs --repo <主repo> [--notes <筆記目錄>] [--workflow <本repo>] [--allow <白名單清單檔>]
node tools/checkDocRefs.mjs --workflow <本repo>   # scope 只有 workflow、手邊沒有專案可對照時
```

- 位置＝本 repo 根目錄 `tools/`；零依賴、report-only、不改檔。
- **檢哪幾類、只給 `--workflow` 時的檢查範圍、誤中怎麼登白名單：全文在 `rules/MAINTENANCE_AND_LETTER.md` §一-5-1**，這裡不重抄。
- ⚠️ **`--repo` 一定要指主 repo，不能指 worktree**——worktree 沒有 `.claude/project-rules/` 那些個人層 symlink，指過去會多出二十幾筆假警報把真問題淹掉。（實測：13 筆 → 40 筆。）
- **語意判斷（狀態過期、雙源、已完成仍掛待辦）仍歸本 skill**，工具不碰。

## 變更紀錄

| 日期 | 變更 |
| --- | --- |
| 2026-11-09 | memory 稽核清理：步驟 4 `workflow` 掃描範圍移除已刪的 career 目錄、補 `hooks/`、`templates/`；新增步驟 4-1「memory 對照制度」為 `workflow` scope 固定一步（只提案、不自寫進制度）＋步驟 5 回報模板加 memory 對照段。 |
| 2026-11-09 | 保鮮第 8 輪修正：步驟 4-1 專案目錄名換算規則改為非英數字元皆換 `-`。 |
| 2026-11-09 | 步驟 6 落帳加輪次命名：「保鮮第 N 輪」、報告資料夾 `freshness-round<N>-<YYYYMMDD>/`，不用 `R<N>`（與 phase-R* 撞名）。 |
| 2026-11-10 | 步驟 3 `workflow` 物證加跑 `hooks/secret-scan-session.sh --all`（資安提案 H 段：settings 明文機密定期全掃）。 |
| 2026-11-20 | 機械檢查工具段改用 `--allow` 白名單清單檔（路徑記在專案個人層）、去掉上游 repo 專名。 |
| 2026-11-20 | 檔頭刪緣起段、scope 段刪「R1 曾發生」事件註記（公開化 B 段 prompt-audit M6）。 |
| 2026-11-24 | `workflow` scope 的排除欄拿掉已刪除的 `rules/archive/`。 |
| 2026-11-24 | 內文日期瘦身（CODING_STYLE §6-1）：修改足跡標籤（〔…立／增訂／定〕）刪除；正反例與實證留事件、刪日期；查證錨點留出處與版本號、刪日期；只剩歷史的子句刪除。 |
| 2026-11-24 | 專案權威檔路徑不再寫死 `docs/front-end/rules/`：只寫檔名 `project-facts.md`／`review-checklist.md`，位置規則見 `MAINTENANCE_AND_LETTER.md` §一-2。 |
| 2026-11-30 | 保鮮掃描修正：步驟 4 `workflow` 掃描範圍補 `agents/`、`tools/` 檔頭註解、`README.en.md`；步驟 4-1 個人偏好類的對照目標改成 `~/.claude/personal/` 底下兩層個人層（原寫已不存在的 `projects/`）。 |
| 2026-11-30 | 保鮮掃描修正：步驟 1、步驟 6 的落帳位置改成「狀態權威檔（profile 契約第 2 欄）」，補上不落帳的兩種情況（狀態權威檔沒有變更紀錄表、個人層沒有筆記設定）；機械檢查工具段只留指令與本 skill 專屬的兩條，其餘改指向 `MAINTENANCE_AND_LETTER.md` §一-5-1。 |
| 2026-12-03 | 改名：repo 名 `claude-workflow` → `agent-relay-kit`（內文全改；變更紀錄表保留舊名，那是歷史）。 |
| 2026-12-04 | workflow scope 現場盤點改查 `~/.claude/agent-relay-rules`、`agent-relay-hooks` 連結與 settings 的 Read 允許規則；`--repo` 警語拿掉已不存在的 `.claude/rules/` symlink。 |
| 2026-12-22 | 補丁審計第二批：刪檔尾心法節；「寫不出佐證改列存疑」併進步驟 5。 |
